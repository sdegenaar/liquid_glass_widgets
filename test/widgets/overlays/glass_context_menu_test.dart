import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' show MaterialApp, Scaffold, ThemeData;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/widgets/shared/glass_focus_region.dart';

class _StatefulTriggerCounter extends StatefulWidget {
  const _StatefulTriggerCounter({
    required this.onInitState,
  });

  final VoidCallback onInitState;

  @override
  State<_StatefulTriggerCounter> createState() =>
      _StatefulTriggerCounterState();
}

class _StatefulTriggerCounterState extends State<_StatefulTriggerCounter> {
  int count = 0;

  @override
  void initState() {
    super.initState();
    widget.onInitState();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => setState(() => count++),
      child: SizedBox(
        width: 160,
        height: 48,
        child: Center(child: Text('Count: $count')),
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget wrapWithApp(Widget child) {
    return CupertinoApp(
      home: CupertinoPageScaffold(
        child: Center(
          child: child,
        ),
      ),
    );
  }

  testWidgets('GlassContextMenu renders child at rest without error',
      (tester) async {
    await tester.pumpWidget(
      wrapWithApp(
        GlassContextMenu(
          actions: [
            GlassContextMenuAction(
              child: const Text('Share'),
              onPressed: () {},
            ),
          ],
          child: const Text('Target Item'),
        ),
      ),
    );

    expect(find.text('Target Item'), findsOneWidget);
    // Menu route is not open yet
    expect(find.text('Share'), findsNothing);
  });

  testWidgets(
      'GlassContextMenu long press opens route with preview and actions',
      (tester) async {
    bool sharePressed = false;
    bool openedCalled = false;
    bool dismissedCalled = false;

    await tester.pumpWidget(
      wrapWithApp(
        GlassContextMenu(
          onOpened: () => openedCalled = true,
          onDismissed: () => dismissedCalled = true,
          actions: [
            GlassContextMenuAction(
              icon: const Icon(CupertinoIcons.share),
              child: const Text('Share'),
              onPressed: () => sharePressed = true,
            ),
            GlassContextMenuAction(
              icon: const Icon(CupertinoIcons.delete),
              isDestructive: true,
              child: const Text('Delete'),
              onPressed: () {},
            ),
          ],
          child: Container(
            key: const ValueKey('target_box'),
            width: 100,
            height: 100,
            color: CupertinoColors.activeBlue,
            child: const Text('Hold Me'),
          ),
        ),
      ),
    );

    expect(find.text('Hold Me'), findsOneWidget);
    expect(find.text('Share'), findsNothing);

    // Long press on target
    final targetFinder = find.byKey(const ValueKey('target_box'));
    final gesture = await tester.startGesture(tester.getCenter(targetFinder));
    await tester
        .pump(const Duration(milliseconds: 200)); // press down compression
    await tester
        .pump(const Duration(milliseconds: 600)); // long press threshold
    await gesture.up();
    await tester.pumpAndSettle();

    expect(openedCalled, isTrue);
    expect(find.text('Share'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);

    // Tap on 'Share' action
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();

    expect(sharePressed, isTrue);
    expect(dismissedCalled, isTrue);
    expect(find.text('Share'), findsNothing);
  });

  testWidgets('GlassContextMenu dismisses on tapping barrier background',
      (tester) async {
    bool dismissedCalled = false;

    await tester.pumpWidget(
      wrapWithApp(
        GlassContextMenu(
          onDismissed: () => dismissedCalled = true,
          actions: [
            GlassContextMenuAction(
              child: const Text('Option 1'),
              onPressed: () {},
            ),
          ],
          child: const SizedBox(
            key: ValueKey('tap_target'),
            width: 120,
            height: 60,
            child: Text('Tap Target'),
          ),
        ),
      ),
    );

    // Long press to open
    final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('tap_target'))));
    await tester.pump(const Duration(milliseconds: 800));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('Option 1'), findsOneWidget);

    // Tap outside at (10, 10)
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(dismissedCalled, isTrue);
    expect(find.text('Option 1'), findsNothing);
  });

  testWidgets('GlassContextMenu secondary tap (right-click) opens immediately',
      (tester) async {
    await tester.pumpWidget(
      wrapWithApp(
        GlassContextMenu(
          actions: [
            GlassContextMenuAction(
              child: const Text('Context Option'),
              onPressed: () {},
            ),
          ],
          child:
              const Text('Right Click Me', key: ValueKey('right_click_target')),
        ),
      ),
    );

    expect(find.text('Context Option'), findsNothing);

    // Secondary tap (right-click)
    await tester.tap(
      find.byKey(const ValueKey('right_click_target')),
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();

    expect(find.text('Context Option'), findsOneWidget);

    // Dismiss
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text('Context Option'), findsNothing);
  });

  testWidgets('GlassContextMenu with custom previewBuilder renders preview',
      (tester) async {
    await tester.pumpWidget(
      wrapWithApp(
        GlassContextMenu(
          previewBuilder: (context) =>
              const Text('Custom Big Preview', key: ValueKey('custom_preview')),
          actions: [
            GlassContextMenuAction(
              child: const Text('Preview Action'),
              onPressed: () {},
            ),
          ],
          child: const Text('Small Item', key: ValueKey('small_item')),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('custom_preview')), findsNothing);

    final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('small_item'))));
    await tester.pump(const Duration(milliseconds: 800));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('custom_preview')), findsOneWidget);
    expect(find.text('Preview Action'), findsOneWidget);

    // Tapping the preview dismisses the context menu
    await tester.tap(find.byKey(const ValueKey('custom_preview')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('custom_preview')), findsNothing);
    expect(find.text('Preview Action'), findsNothing);
  });

  testWidgets(
      'GlassContextMenuAction renders icons, selection checkmark, and destructive styling',
      (tester) async {
    await tester.pumpWidget(
      wrapWithApp(
        Column(
          children: [
            GlassContextMenuAction(
              icon: const Icon(CupertinoIcons.heart),
              iconPosition: GlassContextMenuIconPosition.leading,
              child: const Text('Leading Favorite'),
            ),
            GlassContextMenuAction(
              icon: const Icon(CupertinoIcons.share),
              iconPosition: GlassContextMenuIconPosition.trailing,
              isSelected: true,
              child: const Text('Selected Option'),
            ),
            GlassContextMenuAction(
              isDestructive: true,
              child: const Text('Delete Permanently'),
            ),
          ],
        ),
      ),
    );

    expect(find.text('Leading Favorite'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.heart), findsOneWidget);
    expect(find.text('Selected Option'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.checkmark), findsOneWidget);
    expect(find.text('Delete Permanently'), findsOneWidget);
  });

  testWidgets('GlassContextMenuAction disabled does not fire callback',
      (tester) async {
    bool tapped = false;

    await tester.pumpWidget(
      wrapWithApp(
        GlassContextMenuAction(
          enabled: false,
          onPressed: () => tapped = true,
          child: const Text('Disabled Action'),
        ),
      ),
    );

    await tester.tap(find.text('Disabled Action'));
    await tester.pumpAndSettle();

    expect(tapped, isFalse);
  });

  testWidgets(
      'showGlassContextMenu opens context menu imperatively at targetRect',
      (tester) async {
    bool executed = false;

    await tester.pumpWidget(
      CupertinoApp(
        home: Builder(
          builder: (context) {
            return CupertinoPageScaffold(
              child: Center(
                child: CupertinoButton(
                  child: const Text('Open Menu'),
                  onPressed: () {
                    showGlassContextMenu<void>(
                      context: context,
                      targetRect: const Rect.fromLTWH(100, 200, 150, 50),
                      actions: [
                        GlassContextMenuAction(
                          child: const Text('Imperative Option'),
                          onPressed: () => executed = true,
                        ),
                      ],
                    );
                  },
                ),
              ),
            );
          },
        ),
      ),
    );

    expect(find.text('Imperative Option'), findsNothing);

    await tester.tap(find.text('Open Menu'));
    await tester.pumpAndSettle();

    expect(find.text('Imperative Option'), findsOneWidget);

    await tester.tap(find.text('Imperative Option'));
    await tester.pumpAndSettle();

    expect(executed, isTrue);
    expect(find.text('Imperative Option'), findsNothing);
  });

  testWidgets('.glassContextMenu() extension method wraps widget correctly',
      (tester) async {
    await tester.pumpWidget(
      wrapWithApp(
        const Text('Extension Item', key: ValueKey('ext_item'))
            .glassContextMenu(
          actions: [
            GlassContextMenuAction(
              child: Text('Ext Action'),
            ),
          ],
        ),
      ),
    );

    expect(find.byKey(const ValueKey('ext_item')), findsOneWidget);

    final gesture = await tester
        .startGesture(tester.getCenter(find.byKey(const ValueKey('ext_item'))));
    await tester.pump(const Duration(milliseconds: 800));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('Ext Action'), findsOneWidget);
  });

  testWidgets('GlassContextMenu supports continuous glide-to-select',
      (tester) async {
    bool glideSelected = false;

    await tester.pumpWidget(
      wrapWithApp(
        GlassContextMenu(
          actions: [
            GlassContextMenuAction(
              child: const Text('First Item'),
              onPressed: () {},
            ),
            GlassContextMenuAction(
              child: const Text('Glide Target'),
              onPressed: () => glideSelected = true,
            ),
          ],
          child:
              const Text('Target Text', key: ValueKey('glide_target_trigger')),
        ),
      ),
    );

    // Open via long press
    final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('glide_target_trigger'))));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Glide Target'), findsOneWidget);

    // Release initial long press
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('Glide Target'), findsOneWidget);

    // Perform glide gesture across open menu items: start on First Item, glide to Glide Target, release
    final glideGesture =
        await tester.startGesture(tester.getCenter(find.text('First Item')));
    await tester.pump();
    final targetCenter = tester.getCenter(find.text('Glide Target'));
    await glideGesture.moveTo(targetCenter);
    await tester.pump();
    await glideGesture.up();
    await tester.pumpAndSettle();

    expect(glideSelected, isTrue);
    expect(find.text('Glide Target'), findsNothing);
  });

  testWidgets('GlassContextMenu respects custom longPressDuration',
      (tester) async {
    bool opened = false;
    await tester.pumpWidget(
      wrapWithApp(
        GlassContextMenu(
          longPressDuration: const Duration(milliseconds: 150),
          onOpened: () => opened = true,
          actions: [
            GlassContextMenuAction(
              child: const Text('Action'),
              onPressed: () {},
            ),
          ],
          child: const Text('Fast Target'),
        ),
      ),
    );

    final gesture =
        await tester.startGesture(tester.getCenter(find.text('Fast Target')));
    await tester.pump(const Duration(milliseconds: 180));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(opened, isTrue);
  });

  testWidgets('GlassContextMenu with GlassMenuItem executes onTap and pops',
      (tester) async {
    bool menuItemTapped = false;

    await tester.pumpWidget(
      wrapWithApp(
        GlassContextMenu(
          actions: [
            GlassMenuItem(
              title: 'Menu Item Title',
              onTap: () => menuItemTapped = true,
            ),
          ],
          child: const Text('Item Target'),
        ),
      ),
    );

    // Open menu
    final gesture =
        await tester.startGesture(tester.getCenter(find.text('Item Target')));
    await tester.pump(const Duration(milliseconds: 800));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('Menu Item Title'), findsOneWidget);

    // Tap the GlassMenuItem
    await tester.tap(find.text('Menu Item Title'));
    await tester.pumpAndSettle();

    expect(menuItemTapped, isTrue);
    expect(find.text('Menu Item Title'), findsNothing);
  });

  testWidgets('tapping outside context menu barrier dismisses the menu',
      (tester) async {
    await tester.pumpWidget(
      wrapWithApp(
        GlassContextMenu(
          actions: [
            GlassContextMenuAction(
              trailing: const Text('Ctrl+D'),
              onPressed: () {},
              child: const Text('Action To Dismiss'),
            ),
          ],
          child: const Text('Barrier Target'),
        ),
      ),
    );

    // Open menu
    final gesture = await tester
        .startGesture(tester.getCenter(find.text('Barrier Target')));
    await tester.pump(const Duration(milliseconds: 800));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('Action To Dismiss'), findsOneWidget);
    expect(find.text('Ctrl+D'), findsOneWidget);

    // Tap outside at top-left corner
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(find.text('Action To Dismiss'), findsNothing);
  });

  testWidgets('tapping lifted target preview dismisses the context menu',
      (tester) async {
    await tester.pumpWidget(
      wrapWithApp(
        GlassContextMenu(
          actions: [
            GlassContextMenuAction(
              onPressed: () {},
              child: const Text('Some Action'),
            ),
          ],
          child: const Text('Preview Target'),
        ),
      ),
    );

    // Open menu
    final gesture = await tester
        .startGesture(tester.getCenter(find.text('Preview Target')));
    await tester.pump(const Duration(milliseconds: 800));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('Some Action'), findsOneWidget);

    // Tap the lifted preview target in the overlay
    await tester.tap(find.text('Preview Target').last);
    await tester.pumpAndSettle();

    expect(find.text('Some Action'), findsNothing);
  });

  testWidgets('GlassContextMenu near bottom edge places platter above target',
      (tester) async {
    await tester.pumpWidget(
      wrapWithApp(
        Align(
          alignment: Alignment.bottomCenter,
          child: GlassContextMenu(
            actions: [
              GlassContextMenuAction(
                onPressed: () {},
                child: const Text('Bottom Action'),
              ),
            ],
            child: const Text('Bottom Target'),
          ),
        ),
      ),
    );

    // Open menu
    final gesture =
        await tester.startGesture(tester.getCenter(find.text('Bottom Target')));
    await tester.pump(const Duration(milliseconds: 800));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('Bottom Action'), findsOneWidget);
  });

  testWidgets(
      'GlassContextMenuAction semanticOnTap and onKeyboardActivate execute action',
      (tester) async {
    int tapCount = 0;
    await tester.pumpWidget(
      wrapWithApp(
        GlassContextMenu(
          actions: [
            GlassContextMenuAction(
              onPressed: () => tapCount++,
              child: const Text('Keyboard Action'),
            ),
          ],
          child: const Text('Keyboard Target'),
        ),
      ),
    );

    // Open menu and activate via semanticOnTap; a duplicate activation on the
    // same closing opening must be ignored (single-choice protection).
    final gesture1 = await tester
        .startGesture(tester.getCenter(find.text('Keyboard Target')));
    await tester.pump(const Duration(milliseconds: 800));
    await gesture1.up();
    await tester.pumpAndSettle();

    final focusRegionFinder = find.byType(GlassFocusRegion);
    expect(focusRegionFinder, findsOneWidget);
    final focusRegion1 = tester.widget<GlassFocusRegion>(focusRegionFinder);
    focusRegion1.semanticOnTap?.call();
    focusRegion1.onKeyboardActivate?.call();
    expect(tapCount, 1);
    await tester.pumpAndSettle();

    // Re-open menu and activate via onKeyboardActivate.
    final gesture2 = await tester
        .startGesture(tester.getCenter(find.text('Keyboard Target')));
    await tester.pump(const Duration(milliseconds: 800));
    await gesture2.up();
    await tester.pumpAndSettle();

    expect(focusRegionFinder, findsOneWidget);
    final focusRegion2 = tester.widget<GlassFocusRegion>(focusRegionFinder);
    focusRegion2.onKeyboardActivate?.call();
    expect(tapCount, 2);
    await tester.pumpAndSettle();
  });

  testWidgets(
      'GlassContextMenu hero morphs from targetRect to preview and back on dismissal',
      (tester) async {
    await tester.pumpWidget(
      wrapWithApp(
        Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 100),
            child: GlassContextMenu(
              actions: [
                GlassContextMenuAction(
                  child: const Text('Edit'),
                  onPressed: () {},
                ),
              ],
              previewBuilder: (_) => Container(
                width: 240,
                height: 180,
                color: CupertinoColors.white,
                child: const Text('Hero Custom Preview'),
              ),
              child: Container(
                key: const ValueKey('row_target'),
                width: 320,
                height: 60,
                color: CupertinoColors.systemGrey,
                child: const Text('Row Target Content'),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Row Target Content'), findsOneWidget);
    expect(find.text('Hero Custom Preview'), findsNothing);

    // Initial position of row
    final rowFinder = find.byKey(const ValueKey('row_target'));
    final initialRowRect = tester.getRect(rowFinder);
    expect(initialRowRect.top, 100.0);
    expect(initialRowRect.width, 320.0);
    expect(initialRowRect.height, 60.0);

    // Long press to open menu
    final gesture = await tester.startGesture(tester.getCenter(rowFinder));
    await tester.pump(const Duration(milliseconds: 800));
    await gesture.up();

    // Pump partially into the transition (frame mid-flight)
    await tester.pump(const Duration(milliseconds: 100));

    // The preview widget is already in tree
    expect(find.text('Hero Custom Preview'), findsOneWidget);

    // Settle to resting position
    await tester.pumpAndSettle();
    expect(find.text('Hero Custom Preview'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);

    // Resting preview is visible
    final previewFinder = find.text('Hero Custom Preview');
    expect(previewFinder, findsOneWidget);

    // Tap outside to dismiss
    await tester.tapAt(const Offset(10, 10));
    // Pump partially: reverses back towards initialRowRect
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    // Context menu is dismissed and row is visible again
    expect(find.text('Hero Custom Preview'), findsNothing);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Row Target Content'), findsOneWidget);
  });

  testWidgets(
      'GlassContextMenu hides target row in background while route is open',
      (tester) async {
    await tester.pumpWidget(
      wrapWithApp(
        GlassContextMenu(
          actions: [
            GlassContextMenuAction(
              child: const Text('Action 1'),
              onPressed: () {},
            ),
          ],
          child: const Text('Target Should Hide'),
        ),
      ),
    );

    // Long press
    final gesture = await tester
        .startGesture(tester.getCenter(find.text('Target Should Hide')));
    await tester.pump(const Duration(milliseconds: 800));
    await gesture.up();
    await tester.pumpAndSettle();

    // The context menu route is open
    expect(find.text('Action 1'), findsOneWidget);

    // In the underlying widget tree, opacity of child is 0.0
    final opacityFinder = find.ancestor(
      of: find.text('Target Should Hide').first,
      matching: find.byType(Opacity),
    );
    expect(opacityFinder, findsWidgets);
    final opacities = tester
        .widgetList<Opacity>(opacityFinder)
        .where((o) => o.opacity == 0.0);
    expect(opacities, isNotEmpty);
  });

  testWidgets(
      'GlassContextMenu performs jump-out with shadow before morphing to rounded rect',
      (tester) async {
    await tester.pumpWidget(
      wrapWithApp(
        Center(
          child: SizedBox(
            width: 320,
            height: 60,
            child: GlassContextMenu(
              rowBorderRadius: 12.0,
              previewBorderRadius: 20.0,
              actions: [
                GlassContextMenuAction(
                  child: const Text('Action Item'),
                  onPressed: () {},
                ),
              ],
              previewBuilder: (_) => const SizedBox(
                width: 220,
                height: 180,
                child: Text('Rounded Rect Preview'),
              ),
              child: const Text('Original Row Item'),
            ),
          ),
        ),
      ),
    );

    // Initial press and hold triggers menu presentation
    final gesture = await tester
        .startGesture(tester.getCenter(find.text('Original Row Item')));
    await tester.pump(const Duration(milliseconds: 800));
    await gesture.up();

    // Stage 1: ~50ms into transition (still inside the lift stage)
    // Row has jumped out with shadow: child is still row item with shadow
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Original Row Item'), findsWidgets);

    // Stage 2: Settle to completed presentation
    await tester.pumpAndSettle();
    expect(find.text('Rounded Rect Preview'), findsOneWidget);
    expect(find.text('Action Item'), findsOneWidget);

    // Dismiss
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    // Returns back to original row
    expect(find.text('Rounded Rect Preview'), findsNothing);
    expect(find.text('Original Row Item'), findsOneWidget);
  });

  testWidgets(
      'GlassContextMenu paints the origin slot colour and removes shadow on return dismissal',
      (tester) async {
    const slotColor = Color(0xFFF2F2F7);
    await tester.pumpWidget(
      wrapWithApp(
        Center(
          child: SizedBox(
            width: 300,
            height: 50,
            child: GlassContextMenu(
              originSlotColor: slotColor,
              actions: [
                GlassContextMenuAction(
                  child: const Text('Action 1'),
                  onPressed: () {},
                ),
              ],
              previewBuilder: (_) => const SizedBox(
                width: 200,
                height: 150,
                child: Text('Preview Content'),
              ),
              child: const Text('Slot Item'),
            ),
          ),
        ),
      ),
    );

    // Open context menu
    final gesture =
        await tester.startGesture(tester.getCenter(find.text('Slot Item')));
    await tester.pump(const Duration(milliseconds: 800));
    await gesture.up();
    await tester.pumpAndSettle();

    // The empty slot shows the supplied page background (not a white slab).
    final slotBoxes = tester.widgetList<ColoredBox>(find.byType(ColoredBox));
    expect(slotBoxes.any((c) => c.color == slotColor), isTrue);

    bool anyCardShadow() =>
        tester.widgetList<DecoratedBox>(find.byType(DecoratedBox)).any((d) =>
            d.decoration is ShapeDecoration &&
            (d.decoration as ShapeDecoration).shadows != null &&
            (d.decoration as ShapeDecoration).shadows!.isNotEmpty);

    // At rest the card carries its drop shadow.
    expect(anyCardShadow(), isTrue);

    // Tap outside to trigger reverse dismissal; the shadow is gone by the end.
    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    expect(anyCardShadow(), isFalse);

    await tester.pumpAndSettle();
    expect(find.text('Slot Item'), findsOneWidget);
  });

  testWidgets(
      'GlassContextMenu holds raised row with drop shadow during press-and-hold dwell and morphs to rectangle on commit',
      (tester) async {
    await tester.pumpWidget(
      wrapWithApp(
        Center(
          child: SizedBox(
            width: 300,
            height: 60,
            child: GlassContextMenu(
              actions: [
                GlassContextMenuAction(
                  child: const Text('Commit Action'),
                  onPressed: () {},
                ),
              ],
              previewBuilder: (_) => Container(
                width: 220,
                height: 160,
                color: CupertinoColors.systemBackground,
                child: const Center(child: Text('Morphed Rectangle Preview')),
              ),
              child: const Text('Hold Dwell Item'),
            ),
          ),
        ),
      ),
    );

    // Touch and hold on the item
    final gesture = await tester
        .startGesture(tester.getCenter(find.text('Hold Dwell Item')));

    // Pump 180ms: gesture recognizer recognizes hold and pushes interactive route
    await tester.pump(const Duration(milliseconds: 180));
    // Pump 150ms: route builds and advances into lift dwell state in overlay
    await tester.pump(const Duration(milliseconds: 150));

    // In dwell state: verify the container has unclipped drop shadow
    final hasShadow = tester
        .widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .any((d) =>
            d.decoration is ShapeDecoration &&
            (d.decoration as ShapeDecoration).shadows != null &&
            (d.decoration as ShapeDecoration).shadows!.isNotEmpty);
    expect(hasShadow, isTrue);

    // The row content is visible in the overlay while the background row is hidden
    expect(find.text('Hold Dwell Item'), findsNWidgets(2));

    // Commit by advancing past commitDuration (total 600ms from touch down)
    await tester.pump(const Duration(milliseconds: 400));
    await gesture.up();
    await tester.pumpAndSettle();

    // After commit: morphed into preview rectangle and actions platter is open
    expect(find.text('Morphed Rectangle Preview'), findsOneWidget);
    expect(find.text('Commit Action'), findsOneWidget);

    // Tap outside to dismiss
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(find.text('Morphed Rectangle Preview'), findsNothing);
    expect(find.text('Hold Dwell Item'), findsOneWidget);
  });

  testWidgets(
      'GlassContextMenu covers disabled state, early interactive cancellation, backdropBlur, destructive hover, and bottom-of-screen preview placement',
      (tester) async {
    // 1. Disabled menu returns child directly
    await tester.pumpWidget(
      wrapWithApp(
        GlassContextMenu(
          enabled: false,
          actions: [
            GlassContextMenuAction(
              child: const Text('Disabled Action'),
              onPressed: () {},
            ),
          ],
          child: const Text('Disabled Child'),
        ),
      ),
    );
    expect(find.text('Disabled Child'), findsOneWidget);

    // 2. Interactive hold cancelled by moving pointer away before commit,
    //    and cancelled by releasing pointer before commit
    await tester.pumpWidget(
      GlassTheme(
        data: const GlassThemeData(brightness: Brightness.dark),
        child: wrapWithApp(
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: SizedBox(
                width: 220,
                height: 50,
                child: GlassContextMenu(
                  backdropBlur: 12.0,
                  actions: [
                    GlassContextMenuAction(
                      isDestructive: true,
                      child: const Text('Destructive Action'),
                      onPressed: () {},
                    ),
                    GlassContextMenuAction(
                      child: const Text('Second Action'),
                      onPressed: () {},
                    ),
                  ],
                  previewBuilder: (_) => const SizedBox(
                    width: 240,
                    height: 360,
                    child: Text('Tall Bottom Preview'),
                  ),
                  child: const Text('Bottom Item'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    // Quick tap rejects _ContextMenuLongPressRecognizer in gesture arena (hits rejectGesture)
    await tester.tap(find.text('Bottom Item').first);
    await tester.pump();

    final itemCenter = tester.getCenter(find.text('Bottom Item').first);

    // Cancel interactive hold by dragging far away (> width * 0.6)
    final g1 = await tester.startGesture(itemCenter);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 50));
    final g1Move = await tester.startGesture(itemCenter);
    await g1Move.moveBy(const Offset(250, 0));
    await g1Move.up();
    await g1.up();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    // Cancel interactive hold by releasing early before commitDuration
    final g2 = await tester.startGesture(itemCenter);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 50));
    final g2Up = await tester.startGesture(itemCenter);
    await g2Up.up();
    await g2.up();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    // Cancel interactive hold via PointerCancelEvent
    final g3 = await tester.startGesture(itemCenter);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 50));
    final g3Cancel = await tester.startGesture(itemCenter);
    await g3Cancel.cancel();
    await g3.cancel();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    // Full hold -> commit -> glide over destructive action -> cancel pointer
    final g4 = await tester.startGesture(itemCenter);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect(find.text('Tall Bottom Preview'), findsOneWidget);

    final destructiveCenter = tester.getCenter(find.text('Destructive Action'));
    final g4Glide = await tester.startGesture(destructiveCenter);
    await g4Glide.moveTo(destructiveCenter);
    await tester.pump();
    await g4Glide.cancel();
    await g4.up();
    await tester.pump();

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
  });

  group(
      'GlassContextMenu iOS 27 spring physics, Reduce Motion & Impeller safety',
      () {
    testWidgets(
        'platter springs open with overshoot, avoids fractional Opacity over useOwnLayer glass, and recoils target on close (~180ms)',
        (tester) async {
      await tester.pumpWidget(
        wrapWithApp(
          Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: 120),
              child: GlassContextMenu(
                actions: [
                  GlassContextMenuAction(
                    child: const Text('Spring Action'),
                    onPressed: () {},
                  ),
                ],
                child: Container(
                  key: const ValueKey('spring_row'),
                  width: 220,
                  height: 52,
                  color: CupertinoColors.systemBlue,
                  child: const Text('Spring Row'),
                ),
              ),
            ),
          ),
        ),
      );

      final restingCenter =
          tester.getCenter(find.byKey(const ValueKey('spring_row')));

      // Trigger non-interactive open via secondary tap (126ms lift + 450ms spring)
      await tester.tap(
        find.byKey(const ValueKey('spring_row')),
        buttons: kSecondaryMouseButton,
      );
      await tester.pump();
      // Advance to ~190ms (64ms into Stage 2 spring open — mid-materialization)
      await tester.pump(const Duration(milliseconds: 190));

      final platterContainerFinder = find.byWidgetPredicate(
        (w) => w is GlassContainer && w.useOwnLayer,
      );
      expect(platterContainerFinder, findsOneWidget);

      // Verify zero fractional Opacity ancestor wraps the useOwnLayer platter
      final ancestorOpacitiesOpen = tester
          .widgetList<Opacity>(
            find.ancestor(
              of: platterContainerFinder,
              matching: find.byType(Opacity),
            ),
          )
          .where((o) => o.opacity > 0.0 && o.opacity < 1.0);
      expect(
        ancestorOpacitiesOpen,
        isEmpty,
        reason:
            'useOwnLayer GlassContainer must never be wrapped in fractional Opacity',
      );

      // Advance to ~415ms (~289ms into open spring -> peak underdamped overshoot > 1.0)
      await tester.pump(const Duration(milliseconds: 225));
      final openPlatterScaleTransform = tester.widget<Transform>(
        find
            .ancestor(
              of: platterContainerFinder,
              matching: find.byType(Transform),
            )
            .first,
      );
      expect(
        openPlatterScaleTransform.transform.storage[0],
        greaterThan(1.005),
        reason: 'iOS 27 open spring (ω0=17, ζ=0.76) overshoots past 1.0',
      );

      // Settle open
      await tester.pumpAndSettle();
      final settledTransform = tester.widget<Transform>(
        find
            .ancestor(
              of: platterContainerFinder,
              matching: find.byType(Transform),
            )
            .first,
      );
      expect(settledTransform.transform.storage[0], closeTo(1.0, 1e-3));

      // Dismiss by tapping outside
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();

      // At 80ms into close: platter is shrinking smoothly with zero fractional Opacity wrapper
      await tester.pump(const Duration(milliseconds: 80));
      expect(platterContainerFinder, findsOneWidget);
      final ancestorOpacitiesClose = tester
          .widgetList<Opacity>(
            find.ancestor(
              of: platterContainerFinder,
              matching: find.byType(Opacity),
            ),
          )
          .where((o) => o.opacity > 0.0 && o.opacity < 1.0);
      expect(ancestorOpacitiesClose, isEmpty);

      // Advance to 180ms into close: hero card exhibits upward catch recoil (dy < restingCenter.dy)
      await tester.pump(const Duration(milliseconds: 100));
      final liftedOverlayRow = find.text('Spring Row').last;
      final recoilCenter = tester.getCenter(liftedOverlayRow);
      expect(
        recoilCenter.dy,
        lessThan(restingCenter.dy - 2.0),
        reason: 'Parallel close catch recoil peaks near ~180ms',
      );

      await tester.pumpAndSettle();
      expect(find.text('Spring Action'), findsNothing);
    });

    testWidgets(
        'respects Reduce Motion (GlassAccessibilityScope & MediaQuery) with instant open/close',
        (tester) async {
      await tester.pumpWidget(
        GlassAccessibilityScope(
          reduceMotion: true,
          child: wrapWithApp(
            GlassContextMenu(
              actions: [
                GlassContextMenuAction(
                  child: const Text('Instant Action'),
                  onPressed: () {},
                ),
              ],
              child: const Text(
                'Reduced Motion Target',
                key: ValueKey('rm_target'),
              ),
            ),
          ),
        ),
      );

      // Secondary click opens immediately on next frame without spring animation
      await tester.tap(
        find.byKey(const ValueKey('rm_target')),
        buttons: kSecondaryMouseButton,
      );
      await tester.pump();
      expect(find.text('Instant Action'), findsOneWidget);

      final platterContainerFinder = find.byWidgetPredicate(
        (w) => w is GlassContainer && w.useOwnLayer,
      );
      final settledTransform = tester.widget<Transform>(
        find
            .ancestor(
              of: platterContainerFinder,
              matching: find.byType(Transform),
            )
            .first,
      );
      expect(settledTransform.transform.storage[0], 1.0);

      // Tapping outside dismisses immediately without lingering animation frames
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      await tester.pump();
      expect(find.text('Instant Action'), findsNothing);
    });
  });

  group('Single-choice & covered-route protection', () {
    testWidgets(
        'tapping GlassContextMenuAction fires once, pops only the menu, and keeps pushed route alive',
        (tester) async {
      int pushActionCount = 0;
      int stayActionCount = 0;
      final navKey = GlobalKey<NavigatorState>();

      await tester.pumpWidget(
        CupertinoApp(
          navigatorKey: navKey,
          home: CupertinoPageScaffold(
            child: Center(
              child: CupertinoButton(
                onPressed: () {
                  navKey.currentState!.push<void>(
                    CupertinoPageRoute<void>(
                      builder: (detailCtx) => CupertinoPageScaffold(
                        child: Center(
                          child: GlassContextMenu(
                            actions: [
                              GlassContextMenuAction(
                                child: const Text('Push Destination'),
                                onPressed: () {
                                  pushActionCount++;
                                  Navigator.of(detailCtx).push<void>(
                                    CupertinoPageRoute<void>(
                                      builder: (_) =>
                                          const CupertinoPageScaffold(
                                        child: Center(
                                          child: Text('Destination Page'),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                              GlassContextMenuAction(
                                child: const Text('Stay On Detail'),
                                onPressed: () => stayActionCount++,
                              ),
                            ],
                            child: const Text('Detail Row'),
                          ),
                        ),
                      ),
                    ),
                  );
                },
                child: const Text('Go To Detail'),
              ),
            ),
          ),
        ),
      );

      // Push Detail Page (stack depth = 2)
      await tester.tap(find.text('Go To Detail'));
      await tester.pumpAndSettle();
      expect(find.text('Detail Row'), findsOneWidget);

      // 1. Open menu and tap 'Stay On Detail': must fire once and NOT pop Detail Page.
      await tester.tap(
        find.text('Detail Row'),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      expect(find.text('Stay On Detail'), findsOneWidget);

      await tester.tap(find.text('Stay On Detail'));
      await tester.pumpAndSettle();

      expect(stayActionCount, 1);
      expect(find.text('Stay On Detail'), findsNothing);
      expect(find.text('Detail Row'), findsOneWidget);

      // 2. Open menu and tap 'Push Destination': must fire once and keep Destination Page open.
      await tester.tap(
        find.text('Detail Row'),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      expect(find.text('Push Destination'), findsOneWidget);

      await tester.tap(find.text('Push Destination'));
      await tester.pumpAndSettle();

      expect(pushActionCount, 1);
      expect(find.text('Push Destination'), findsNothing);
      expect(find.text('Destination Page'), findsOneWidget);
    });

    testWidgets(
        'tapping GlassMenuItem inside GlassContextMenu fires once and pops only the menu',
        (tester) async {
      int itemTapCount = 0;
      final navKey = GlobalKey<NavigatorState>();

      await tester.pumpWidget(
        CupertinoApp(
          navigatorKey: navKey,
          home: CupertinoPageScaffold(
            child: Center(
              child: CupertinoButton(
                onPressed: () {
                  navKey.currentState!.push<void>(
                    CupertinoPageRoute<void>(
                      builder: (_) => CupertinoPageScaffold(
                        child: Center(
                          child: GlassContextMenu(
                            actions: [
                              GlassMenuItem(
                                title: 'Menu Item Once',
                                onTap: () => itemTapCount++,
                              ),
                            ],
                            child: const Text('Detail Menu Item Row'),
                          ),
                        ),
                      ),
                    ),
                  );
                },
                child: const Text('Open Detail'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Detail'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.text('Detail Menu Item Row'),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      expect(find.text('Menu Item Once'), findsOneWidget);

      await tester.tap(find.text('Menu Item Once'));
      await tester.pumpAndSettle();

      expect(itemTapCount, 1);
      expect(find.text('Menu Item Once'), findsNothing);
      expect(find.text('Detail Menu Item Row'), findsOneWidget);
    });

    testWidgets(
        'glide-to-select onto an action fires exactly once and pops only the menu',
        (tester) async {
      int firstCount = 0;
      int glideCount = 0;
      final navKey = GlobalKey<NavigatorState>();

      await tester.pumpWidget(
        CupertinoApp(
          navigatorKey: navKey,
          home: CupertinoPageScaffold(
            child: Center(
              child: CupertinoButton(
                onPressed: () {
                  navKey.currentState!.push<void>(
                    CupertinoPageRoute<void>(
                      builder: (_) => CupertinoPageScaffold(
                        child: Center(
                          child: GlassContextMenu(
                            actions: [
                              GlassContextMenuAction(
                                child: const Text('First Glide Item'),
                                onPressed: () => firstCount++,
                              ),
                              GlassContextMenuAction(
                                child: const Text('Glide Once Action'),
                                onPressed: () => glideCount++,
                              ),
                            ],
                            child: const Text('Long Press Glide Row'),
                          ),
                        ),
                      ),
                    ),
                  );
                },
                child: const Text('Push Page'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Push Page'));
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Long Press Glide Row')),
      );
      await tester.pump(const Duration(milliseconds: 800));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('Glide Once Action'), findsOneWidget);

      final glideGesture = await tester.startGesture(
        tester.getCenter(find.text('First Glide Item')),
      );
      await tester.pump();
      await glideGesture
          .moveTo(tester.getCenter(find.text('Glide Once Action')));
      await tester.pump();
      await glideGesture.up();
      await tester.pumpAndSettle();

      expect(firstCount, 0);
      expect(glideCount, 1);
      expect(find.text('Glide Once Action'), findsNothing);
      expect(find.text('Long Press Glide Row'), findsOneWidget);
    });

    testWidgets(
        'ignores action and scrim taps during closing animation without popping underlying route',
        (tester) async {
      int firstCount = 0;
      int secondCount = 0;
      final navKey = GlobalKey<NavigatorState>();

      await tester.pumpWidget(
        CupertinoApp(
          navigatorKey: navKey,
          home: CupertinoPageScaffold(
            child: Center(
              child: CupertinoButton(
                onPressed: () {
                  navKey.currentState!.push<void>(
                    CupertinoPageRoute<void>(
                      builder: (_) => CupertinoPageScaffold(
                        child: Center(
                          child: GlassContextMenu(
                            actions: [
                              GlassContextMenuAction(
                                child: const Text('First Choice'),
                                onPressed: () => firstCount++,
                              ),
                              GlassContextMenuAction(
                                child: const Text('Second Choice'),
                                onPressed: () => secondCount++,
                              ),
                            ],
                            child: const Text('Detail Target'),
                          ),
                        ),
                      ),
                    ),
                  );
                },
                child: const Text('Push Detail'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Push Detail'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.text('Detail Target'),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();

      final secondPos = tester.getCenter(find.text('Second Choice'));

      // Tap first choice to start closing animation.
      await tester.tap(find.text('First Choice'));
      await tester.pump(const Duration(milliseconds: 50));

      // Attempt to tap second choice and scrim while menu is closing.
      await tester.tapAt(secondPos);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      expect(firstCount, 1);
      expect(secondCount, 0);
      expect(find.text('Detail Target'), findsOneWidget);
    });

    testWidgets(
        'ignores global pointer events and actions while covered by another route',
        (tester) async {
      int coveredActionCount = 0;
      final navKey = GlobalKey<NavigatorState>();

      await tester.pumpWidget(
        CupertinoApp(
          navigatorKey: navKey,
          home: CupertinoPageScaffold(
            child: Center(
              child: GlassContextMenu(
                actions: [
                  GlassContextMenuAction(
                    child: const Text('Covered Action'),
                    onPressed: () => coveredActionCount++,
                  ),
                ],
                child: const Text('Underlying Row'),
              ),
            ),
          ),
        ),
      );

      // Open context menu.
      await tester.tap(
        find.text('Underlying Row'),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();

      final actionPos = tester.getCenter(find.text('Covered Action'));

      // Push a covering route on top of the context menu.
      navKey.currentState!.push<void>(
        CupertinoPageRoute<void>(
          builder: (_) => const CupertinoPageScaffold(
            child: Center(child: Text('Covering Route')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Covering Route'), findsOneWidget);

      // Tap at the exact global coordinates of the covered menu action.
      await tester.tapAt(actionPos);
      await tester.pumpAndSettle();

      // Covered menu must NOT fire its action or pop the covering route.
      expect(coveredActionCount, 0);
      expect(find.text('Covering Route'), findsOneWidget);

      // Pop covering route; underlying context menu remains usable.
      navKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.text('Covered Action'), findsOneWidget);

      await tester.tap(find.text('Covered Action'));
      await tester.pumpAndSettle();
      expect(coveredActionCount, 1);
      expect(find.text('Covered Action'), findsNothing);
    });

    testWidgets(
        'cancels uncommitted interactive lift cleanly when covered by another route',
        (tester) async {
      int dismissedCount = 0;
      final navKey = GlobalKey<NavigatorState>();

      await tester.pumpWidget(
        CupertinoApp(
          navigatorKey: navKey,
          home: CupertinoPageScaffold(
            child: Center(
              child: GlassContextMenu(
                onDismissed: () => dismissedCount++,
                actions: [
                  GlassContextMenuAction(
                    child: const Text('Uncommitted Action'),
                    onPressed: () {},
                  ),
                ],
                child: const SizedBox(
                  width: 180,
                  height: 48,
                  child: Center(child: Text('Lift Dwell Target')),
                ),
              ),
            ),
          ),
        ),
      );

      // Start interactive press-and-hold lift dwell (past 180ms recognizer
      // activation, before 700ms commit).
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Lift Dwell Target')),
      );
      await tester.pump(const Duration(milliseconds: 220));
      await tester.pump(const Duration(milliseconds: 50));

      // Menu route is lifted (overlay draws lifted copy alongside hidden child),
      // but action platter has not committed yet.
      expect(find.text('Lift Dwell Target'), findsNWidgets(2));
      expect(find.text('Uncommitted Action'), findsNothing);

      // Push a covering route while still in uncommitted lift dwell.
      navKey.currentState!.push<void>(
        CupertinoPageRoute<void>(
          builder: (_) => const CupertinoPageScaffold(
            child: Center(child: Text('Interrupting Route')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Interrupting Route'), findsOneWidget);

      // Let commitDuration elapse and lift finger.
      await tester.pump(const Duration(milliseconds: 700));
      await gesture.up();
      await tester.pumpAndSettle();

      // Pop the covering route: uncommitted lift route must be cleanly gone
      // (no stuck 1.038x ghost card).
      navKey.currentState!.pop();
      await tester.pumpAndSettle();

      expect(dismissedCount, 1);
      expect(find.text('Lift Dwell Target'), findsOneWidget);
      expect(find.text('Uncommitted Action'), findsNothing);
    });

    testWidgets(
        'single long-press glide release onto GlassPalettePicker(closeMenuOnSelect: false) fires onChanged exactly once',
        (tester) async {
      final selections = <Color>[];
      final staticKey = GlobalKey();
      late BuildContext hostContext;

      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoPageScaffold(
            child: Builder(
              builder: (context) {
                hostContext = context;
                return Center(
                  child: GlassContextMenu(
                    actions: [
                      GlassPalettePicker<Color>(
                        title: 'Tag Color',
                        closeMenuOnSelect: false,
                        value: CupertinoColors.systemRed,
                        onChanged: selections.add,
                        options: const [
                          GlassPaletteOption.color(
                            value: CupertinoColors.systemRed,
                            color: CupertinoColors.systemRed,
                            semanticLabel: 'Red',
                          ),
                          GlassPaletteOption.color(
                            value: CupertinoColors.systemGreen,
                            color: CupertinoColors.systemGreen,
                            semanticLabel: 'Green',
                          ),
                          GlassPaletteOption.color(
                            value: CupertinoColors.systemBlue,
                            color: CupertinoColors.systemBlue,
                            semanticLabel: 'Blue',
                          ),
                        ],
                      ),
                      GlassContextMenuAction(
                        onPressed: () {},
                        child: const Text('Copy'),
                      ),
                    ],
                    child: const SizedBox(
                      width: 180,
                      height: 48,
                      child: Center(child: Text('Palette Glide Row')),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );

      // 1. Open menu via long-press, then glide across swatches and release.
      final openGesture = await tester.startGesture(
        tester.getCenter(find.text('Palette Glide Row')),
      );
      await tester.pump(const Duration(milliseconds: 800));
      await openGesture.up();
      await tester.pumpAndSettle();

      expect(find.text('Tag Color'), findsOneWidget);
      final redCenter = tester.getCenter(find.bySemanticsLabel('Red').last);
      final greenCenter = tester.getCenter(find.bySemanticsLabel('Green').last);
      final blueCenter = tester.getCenter(find.bySemanticsLabel('Blue').last);

      final glideGesture = await tester.startGesture(redCenter);
      await tester.pump();
      await glideGesture.moveTo(greenCenter);
      await tester.pump();
      await glideGesture.up();
      await tester.pumpAndSettle();

      // Glide release fires onChanged once and keeps the menu open.
      expect(selections, [CupertinoColors.systemGreen]);
      expect(find.text('Tag Color'), findsOneWidget);

      // Direct tap also fires onChanged once and keeps the menu open.
      await tester.tapAt(blueCenter);
      await tester.pumpAndSettle();
      expect(
        selections,
        [CupertinoColors.systemGreen, CupertinoColors.systemBlue],
      );
      expect(find.text('Tag Color'), findsOneWidget);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Tag Color'), findsNothing);

      // 2. Verify same-turn onLongPressEnd + global PointerUpEvent deduplication:
      // when endGlide() commits a palette target and the trailing global
      // PointerUpEvent arrives on the same event dispatch, pointerUpHandled
      // prevents a duplicate onChanged call.
      selections.clear();
      final future = showGlassContextMenu<void>(
        context: hostContext,
        targetRect: const Rect.fromLTWH(310, 276, 180, 48),
        routeStaticKey: staticKey,
        actions: [
          GlassPalettePicker<Color>(
            title: 'Dedup Color',
            closeMenuOnSelect: false,
            value: CupertinoColors.systemRed,
            onChanged: selections.add,
            options: const [
              GlassPaletteOption.color(
                value: CupertinoColors.systemRed,
                color: CupertinoColors.systemRed,
                semanticLabel: 'Red',
              ),
              GlassPaletteOption.color(
                value: CupertinoColors.systemGreen,
                color: CupertinoColors.systemGreen,
                semanticLabel: 'Green',
              ),
            ],
          ),
        ],
      );
      await tester.pumpAndSettle();

      final dedupGreenCenter =
          tester.getCenter(find.bySemanticsLabel('Green').last);
      final dynamic routeStaticState = staticKey.currentState;
      routeStaticState.updateGlidePosition(dedupGreenCenter);
      // Simulate onLongPressEnd immediately followed by the global
      // PointerUpEvent in the same synchronous dispatch before microtasks run.
      routeStaticState.endGlide();
      GestureBinding.instance.handlePointerEvent(
        PointerUpEvent(position: dedupGreenCenter),
      );
      await tester.pumpAndSettle();

      expect(selections, [CupertinoColors.systemGreen]);
      expect(find.text('Dedup Color'), findsOneWidget);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await future;
    });

    testWidgets(
        'direct tap on GlassPalettePicker(closeMenuOnSelect: false) inside open menu fires onChanged and haptic exactly once',
        (tester) async {
      final selections = <Color>[];
      final haptics = <String>[];

      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add('${call.arguments}');
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );

      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoPageScaffold(
            child: Center(
              child: GlassContextMenu(
                actions: [
                  GlassPalettePicker<Color>(
                    title: 'Direct Tap Color',
                    closeMenuOnSelect: false,
                    value: CupertinoColors.systemRed,
                    onChanged: selections.add,
                    options: const [
                      GlassPaletteOption.color(
                        value: CupertinoColors.systemRed,
                        color: CupertinoColors.systemRed,
                        semanticLabel: 'Red',
                      ),
                      GlassPaletteOption.color(
                        value: CupertinoColors.systemBlue,
                        color: CupertinoColors.systemBlue,
                        semanticLabel: 'Blue',
                      ),
                    ],
                  ),
                ],
                child: const SizedBox(
                  width: 180,
                  height: 48,
                  child: Center(child: Text('Direct Tap Row')),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(
        find.text('Direct Tap Row'),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      expect(find.text('Direct Tap Color'), findsOneWidget);

      haptics.clear();
      await tester.tap(find.bySemanticsLabel('Blue').last);
      await tester.pumpAndSettle();

      expect(selections, [CupertinoColors.systemBlue]);
      expect(haptics, hasLength(1));
      expect(find.text('Direct Tap Color'), findsOneWidget);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
    });
  });

  group('Typography & DefaultTextStyle preservation', () {
    testWidgets(
        'showGlassContextMenu and GlassContextMenu preserve ambient DefaultTextStyle in MaterialApp',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            fontFamily: 'CustomBodyFont',
            fontFamilyFallback: const ['NotoSansCJK', 'AppleColorEmoji'],
          ),
          home: Scaffold(
            body: Center(
              child: GlassContextMenu(
                actions: [
                  GlassContextMenuAction(
                    child: const Text('Share Item'),
                    onPressed: () {},
                  ),
                ],
                child: const Text('Material Row'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(
        find.text('Material Row'),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();

      // The lifted previewChild is the last 'Material Row' in the overlay.
      final liftedElement = tester.element(find.text('Material Row').last);
      final liftedStyle = DefaultTextStyle.of(liftedElement).style;
      expect(liftedStyle.decoration, isNot(TextDecoration.underline));
      expect(liftedStyle.fontFamily, 'CustomBodyFont');
      expect(
        liftedStyle.fontFamilyFallback,
        containsAll(<String>['NotoSansCJK', 'AppleColorEmoji']),
      );

      // GlassContextMenuAction also preserves fontFamily and fontFamilyFallback from ambient style.
      final actionElement = tester.element(find.text('Share Item'));
      final actionStyle = DefaultTextStyle.of(actionElement).style;
      expect(actionStyle.decoration, TextDecoration.none);
      expect(actionStyle.fontFamily, 'CustomBodyFont');
      expect(
        actionStyle.fontFamilyFallback,
        containsAll(<String>['NotoSansCJK', 'AppleColorEmoji']),
      );
    });

    testWidgets(
        'GlassContextMenuAction merges fontFamilyFallback from CupertinoTheme and ambient DefaultTextStyle',
        (tester) async {
      await tester.pumpWidget(
        CupertinoApp(
          theme: const CupertinoThemeData(
            textTheme: CupertinoTextThemeData(
              textStyle: TextStyle(
                fontFamily: 'BrandSans',
                fontFamilyFallback: <String>['HiraginoSans'],
              ),
            ),
          ),
          home: CupertinoPageScaffold(
            child: DefaultTextStyle(
              style: const TextStyle(
                fontFamilyFallback: <String>['NotoSansJP', 'HiraginoSans'],
              ),
              child: Center(
                child: GlassContextMenuAction(
                  onPressed: () {},
                  child: const Text('Localized Action'),
                ),
              ),
            ),
          ),
        ),
      );

      final actionElement = tester.element(find.text('Localized Action'));
      final style = DefaultTextStyle.of(actionElement).style;
      expect(style.fontFamily, 'BrandSans');
      expect(style.fontFamilyFallback, <String>['HiraginoSans', 'NotoSansJP']);
    });

    testWidgets(
        'explicit subtree CupertinoTheme fontFamily wins over ambient DefaultTextStyle and MaterialApp without Scaffold does not leak monospace',
        (tester) async {
      // 1. Subtree CupertinoTheme fontFamily overrides MaterialApp / DefaultTextStyle
      // both standalone and inside an open GlassContextMenu overlay.
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'OuterMaterialFont'),
          home: Scaffold(
            body: Center(
              child: CupertinoTheme(
                data: const CupertinoThemeData(
                  textTheme: CupertinoTextThemeData(
                    textStyle: TextStyle(fontFamily: 'SubtreeCupertinoFont'),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GlassContextMenuAction(
                      onPressed: () {},
                      child: const Text('Standalone Action'),
                    ),
                    GlassContextMenu(
                      actions: [
                        GlassContextMenuAction(
                          onPressed: () {},
                          child: const Text('Overlay Action'),
                        ),
                      ],
                      child: const Text('Subtree Trigger'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      final standaloneStyle =
          DefaultTextStyle.of(tester.element(find.text('Standalone Action')))
              .style;
      expect(standaloneStyle.fontFamily, 'SubtreeCupertinoFont');

      await tester.tap(
        find.text('Subtree Trigger'),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();

      final overlayActionStyle =
          DefaultTextStyle.of(tester.element(find.text('Overlay Action')))
              .style;
      expect(overlayActionStyle.fontFamily, 'SubtreeCupertinoFont');

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // 2. MaterialApp without Scaffold/Material has WidgetsApp's yellow-underlined
      // 'monospace' error DefaultTextStyle; neither the overlay nor
      // GlassContextMenuAction may leak 'monospace'.
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GlassContextMenuAction(
                  onPressed: () {},
                  child: const Text('Bare Standalone'),
                ),
                GlassContextMenu(
                  actions: [
                    GlassContextMenuAction(
                      onPressed: () {},
                      child: const Text('Bare Overlay Action'),
                    ),
                  ],
                  child: const Text('Bare Trigger'),
                ),
              ],
            ),
          ),
        ),
      );

      final bareStandaloneStyle =
          DefaultTextStyle.of(tester.element(find.text('Bare Standalone')))
              .style;
      expect(bareStandaloneStyle.fontFamily, isNot('monospace'));

      await tester.tap(
        find.text('Bare Trigger'),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();

      final bareOverlayStyle =
          DefaultTextStyle.of(tester.element(find.text('Bare Overlay Action')))
              .style;
      expect(bareOverlayStyle.fontFamily, isNot('monospace'));
      expect(bareOverlayStyle.decoration, TextDecoration.none);
    });

    testWidgets(
        'trigger DefaultTextStyle does not leak color/underline/weight into overlay and live brightness updates remain reactive',
        (tester) async {
      final brightnessNotifier = ValueNotifier<Brightness>(Brightness.light);
      addTearDown(brightnessNotifier.dispose);

      const triggerLeakColor = Color(0xFFFF1234);

      await tester.pumpWidget(
        ValueListenableBuilder<Brightness>(
          valueListenable: brightnessNotifier,
          builder: (context, brightness, _) {
            return GlassTheme(
              data: GlassThemeData(brightness: brightness),
              child: CupertinoApp(
                theme: CupertinoThemeData(brightness: brightness),
                home: CupertinoPageScaffold(
                  child: Center(
                    child: DefaultTextStyle(
                      style: const TextStyle(
                        color: triggerLeakColor,
                        decoration: TextDecoration.underline,
                        fontWeight: FontWeight.w900,
                        fontSize: 30,
                        fontFamily: 'TriggerFont',
                        fontFamilyFallback: <String>['TriggerFallback'],
                      ),
                      child: GlassContextMenu(
                        previewBuilder: (_) => const SizedBox(
                          width: 220,
                          height: 120,
                          child: Center(child: Text('Live Preview Text')),
                        ),
                        actions: [
                          GlassContextMenuAction(
                            trailing: const Text('Cmd+K'),
                            onPressed: () {},
                            child: const Text('Live Action Text'),
                          ),
                          GlassMenuItem(
                            title: 'Live Menu Item',
                            onTap: () {},
                          ),
                        ],
                        child: const Text('Styled Trigger'),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );

      await tester.tap(
        find.text('Styled Trigger'),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();

      final previewStyleLight =
          DefaultTextStyle.of(tester.element(find.text('Live Preview Text')))
              .style;
      final trailingStyleLight =
          DefaultTextStyle.of(tester.element(find.text('Cmd+K'))).style;
      final actionStyleLight =
          DefaultTextStyle.of(tester.element(find.text('Live Action Text')))
              .style;

      // Trigger-local color, underline, weight, and size must NOT leak.
      expect(previewStyleLight.color!.toARGB32(),
          isNot(triggerLeakColor.toARGB32()));
      expect(previewStyleLight.color!.toARGB32(),
          CupertinoColors.label.color.toARGB32());
      expect(previewStyleLight.decoration, TextDecoration.none);
      expect(previewStyleLight.fontWeight, isNot(FontWeight.w900));
      expect(previewStyleLight.fontSize, isNot(30));
      expect(previewStyleLight.fontFamily, 'TriggerFont');
      expect(previewStyleLight.fontFamilyFallback, contains('TriggerFallback'));

      expect(trailingStyleLight.color!.toARGB32(),
          isNot(triggerLeakColor.toARGB32()));
      expect(trailingStyleLight.decoration, TextDecoration.none);
      expect(trailingStyleLight.fontWeight, isNot(FontWeight.w900));

      expect(actionStyleLight.color!.toARGB32(),
          isNot(triggerLeakColor.toARGB32()));
      expect(actionStyleLight.decoration, TextDecoration.none);
      expect(actionStyleLight.fontFamilyFallback, contains('TriggerFallback'));

      // Switching brightness while the menu is open must update live colors.
      brightnessNotifier.value = Brightness.dark;
      await tester.pumpAndSettle();

      final previewStyleDark =
          DefaultTextStyle.of(tester.element(find.text('Live Preview Text')))
              .style;
      final trailingStyleDark =
          DefaultTextStyle.of(tester.element(find.text('Cmd+K'))).style;
      final actionStyleDark =
          DefaultTextStyle.of(tester.element(find.text('Live Action Text')))
              .style;

      expect(previewStyleDark.color!.toARGB32(),
          CupertinoColors.label.darkColor.toARGB32());
      expect(previewStyleDark.color!.toARGB32(),
          isNot(previewStyleLight.color!.toARGB32()));
      expect(trailingStyleDark.color!.toARGB32(),
          CupertinoColors.label.darkColor.toARGB32());
      expect(actionStyleDark.color!.toARGB32(),
          CupertinoColors.label.darkColor.toARGB32());

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
    });
  });

  group('waitForLongPress & RawGestureDetector semantics', () {
    testWidgets(
        'waitForLongPress: true preserves slow taps (< longPressDuration) and opens after full duration',
        (tester) async {
      int rowTapCount = 0;
      int openedCount = 0;
      int actionCount = 0;

      await tester.pumpWidget(
        wrapWithApp(
          GlassContextMenu(
            waitForLongPress: true,
            longPressDuration: kLongPressTimeout,
            onOpened: () => openedCount++,
            actions: [
              GlassContextMenuAction(
                child: const Text('Standard LP Action'),
                onPressed: () => actionCount++,
              ),
            ],
            child: GestureDetector(
              onTap: () => rowTapCount++,
              child: const SizedBox(
                width: 180,
                height: 48,
                child: Center(child: Text('Tappable Row')),
              ),
            ),
          ),
        ),
      );

      // Verify GlassContextMenu's own RawGestureDetector keeps semantics active
      // so VoiceOver/TalkBack/Switch Access can invoke SemanticsAction.longPress.
      final rawDetector = tester.widget<RawGestureDetector>(
        find
            .descendant(
              of: find.byType(GlassContextMenu),
              matching: find.byType(RawGestureDetector),
            )
            .first,
      );
      expect(rawDetector.excludeFromSemantics, isFalse);

      final center = tester.getCenter(find.text('Tappable Row'));

      // Slow tap (350ms > 180ms interactive lift, < 500ms kLongPressTimeout)
      // must NOT cancel the row's tap or open the menu.
      final slowTap = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 350));
      await slowTap.up();
      await tester.pumpAndSettle();

      expect(rowTapCount, 1);
      expect(openedCount, 0);
      expect(find.text('Standard LP Action'), findsNothing);

      // Full long-press (> 500ms) opens and immediately commits the menu.
      final longPress = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 520));
      await longPress.up();
      await tester.pumpAndSettle();

      expect(rowTapCount, 1);
      expect(openedCount, 1);
      expect(find.text('Standard LP Action'), findsOneWidget);

      await tester.tap(find.text('Standard LP Action'));
      await tester.pumpAndSettle();
      expect(actionCount, 1);
      expect(find.text('Standard LP Action'), findsNothing);
    });

    testWidgets(
        '.glassContextMenu() forwards waitForLongPress, starts Stage 2 immediately, and supports glide-to-select once open',
        (tester) async {
      int rowTapCount = 0;
      int actionCount = 0;

      await tester.pumpWidget(
        wrapWithApp(
          GestureDetector(
            onTap: () => rowTapCount++,
            child: const SizedBox(
              width: 180,
              height: 48,
              child: Center(child: Text('Ext LP Target')),
            ),
          ).glassContextMenu(
            waitForLongPress: true,
            longPressDuration: kLongPressTimeout,
            actions: [
              GlassContextMenuAction(
                child: const Text('Ext First Action'),
                onPressed: () {},
              ),
              GlassContextMenuAction(
                child: const Text('Ext Glide Action'),
                onPressed: () => actionCount++,
              ),
            ],
          ),
        ),
      );

      final center = tester.getCenter(find.text('Ext LP Target'));

      // Slow tap succeeds without opening menu.
      final slowTap = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 350));
      await slowTap.up();
      await tester.pumpAndSettle();
      expect(rowTapCount, 1);
      expect(find.text('Ext Glide Action'), findsNothing);

      // Full long-press opens with commitDuration == Duration.zero, jumping
      // straight to _kLiftSplit so Stage 2 platter materializes immediately
      // without a 99ms linear lift delay.
      final gesture = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 520));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Ext Glide Action'), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();

      // Glide across menu items selects exactly once.
      final glide = await tester.startGesture(
        tester.getCenter(find.text('Ext First Action')),
      );
      await tester.pump();
      await glide.moveTo(tester.getCenter(find.text('Ext Glide Action')));
      await tester.pump();
      await glide.up();
      await tester.pumpAndSettle();

      expect(actionCount, 1);
      expect(find.text('Ext Glide Action'), findsNothing);
    });

    testWidgets(
        'updating waitForLongPress and longPressDuration dynamically takes effect on existing recognizer',
        (tester) async {
      int openedCount = 0;

      Widget buildMenu({
        required bool waitForLongPress,
        required Duration longPressDuration,
      }) {
        return wrapWithApp(
          GlassContextMenu(
            waitForLongPress: waitForLongPress,
            longPressDuration: longPressDuration,
            onOpened: () => openedCount++,
            actions: [
              GlassContextMenuAction(
                child: const Text('Dynamic LP Action'),
                onPressed: () {},
              ),
            ],
            child: const SizedBox(
              width: 180,
              height: 48,
              child: Center(child: Text('Dynamic LP Target')),
            ),
          ),
        );
      }

      await tester.pumpWidget(
        buildMenu(
          waitForLongPress: true,
          longPressDuration: const Duration(milliseconds: 500),
        ),
      );

      final center = tester.getCenter(find.text('Dynamic LP Target'));
      final shortHold = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 220));
      await shortHold.up();
      await tester.pumpAndSettle();
      expect(openedCount, 0);

      // Shorten longPressDuration on the same mounted GlassContextMenu.
      await tester.pumpWidget(
        buildMenu(
          waitForLongPress: true,
          longPressDuration: const Duration(milliseconds: 120),
        ),
      );

      final updatedHold = await tester.startGesture(center);
      await tester.pump(const Duration(milliseconds: 160));
      await updatedHold.up();
      await tester.pumpAndSettle();

      expect(openedCount, 1);
      expect(find.text('Dynamic LP Action'), findsOneWidget);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
    });

    testWidgets(
        'toggling enabled and empty actions preserves child State without remounting',
        (tester) async {
      int initStateCount = 0;
      bool enabled = true;
      bool hasActions = true;
      late StateSetter outerSetState;

      await tester.pumpWidget(
        wrapWithApp(
          StatefulBuilder(
            builder: (context, setState) {
              outerSetState = setState;
              return GlassContextMenu(
                enabled: enabled,
                actions: hasActions
                    ? [
                        GlassContextMenuAction(
                          child: const Text('Stable Action'),
                          onPressed: () {},
                        ),
                      ]
                    : const [],
                child: _StatefulTriggerCounter(
                  onInitState: () => initStateCount++,
                ),
              );
            },
          ),
        ),
      );

      expect(initStateCount, 1);
      expect(find.text('Count: 0'), findsOneWidget);

      await tester.tap(find.text('Count: 0'));
      await tester.pump();
      expect(find.text('Count: 1'), findsOneWidget);

      // Disable: child State must remain intact and menu must not open.
      outerSetState(() => enabled = false);
      await tester.pump();
      expect(initStateCount, 1);
      expect(find.text('Count: 1'), findsOneWidget);

      await tester.tap(
        find.text('Count: 1'),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      expect(find.text('Stable Action'), findsNothing);

      // Re-enable with empty actions: child State must remain intact and menu must not open.
      outerSetState(() {
        enabled = true;
        hasActions = false;
      });
      await tester.pump();
      expect(initStateCount, 1);
      expect(find.text('Count: 1'), findsOneWidget);

      await tester.tap(
        find.text('Count: 1'),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      expect(find.text('Stable Action'), findsNothing);

      // Restore actions: child State must still remain intact and menu works again.
      outerSetState(() => hasActions = true);
      await tester.pump();
      expect(initStateCount, 1);
      expect(find.text('Count: 1'), findsOneWidget);

      await tester.tap(
        find.text('Count: 1'),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      expect(find.text('Stable Action'), findsOneWidget);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
    });

    testWidgets('SemanticsAction.longPress opens GlassContextMenu when enabled',
        (tester) async {
      final handle = tester.ensureSemantics();

      int openedCount = 0;
      bool enabled = true;
      late StateSetter outerSetState;

      await tester.pumpWidget(
        wrapWithApp(
          StatefulBuilder(
            builder: (context, setState) {
              outerSetState = setState;
              return GlassContextMenu(
                enabled: enabled,
                onOpened: () => openedCount++,
                actions: [
                  GlassContextMenuAction(
                    child: const Text('Semantic Menu Action'),
                    onPressed: () {},
                  ),
                ],
                child: const SizedBox(
                  width: 180,
                  height: 48,
                  child: Center(child: Text('Accessible Trigger')),
                ),
              );
            },
          ),
        ),
      );

      final semanticsNode =
          tester.getSemantics(find.text('Accessible Trigger'));
      expect(
        semanticsNode.getSemanticsData().hasAction(SemanticsAction.longPress),
        isTrue,
      );

      tester.binding.pipelineOwner.semanticsOwner!.performAction(
        semanticsNode.id,
        SemanticsAction.longPress,
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      expect(openedCount, 1);
      expect(find.text('Semantic Menu Action'), findsOneWidget);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // When disabled, SemanticsAction.longPress must not be exposed.
      outerSetState(() => enabled = false);
      await tester.pump();
      final disabledNode = tester.getSemantics(find.text('Accessible Trigger'));
      expect(
        disabledNode.getSemanticsData().hasAction(SemanticsAction.longPress),
        isFalse,
      );
      handle.dispose();
    });
  });

  group('Custom preview viewport clamping', () {
    testWidgets(
        'landscape phone with bottom trigger, custom preview, and 4 actions '
        'opens without ArgumentError and keeps platter maximally visible',
        (tester) async {
      tester.view.physicalSize = const Size(852, 393);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoPageScaffold(
            child: Stack(
              children: [
                Positioned(
                  left: 326,
                  top: 210,
                  child: GlassContextMenu(
                    actions: [
                      GlassContextMenuAction(
                        child: const Text('Copy'),
                        onPressed: () {},
                      ),
                      GlassContextMenuAction(
                        child: const Text('Share'),
                        onPressed: () {},
                      ),
                      GlassContextMenuAction(
                        child: const Text('Pin'),
                        onPressed: () {},
                      ),
                      GlassContextMenuAction(
                        isDestructive: true,
                        child: const Text('Delete'),
                        onPressed: () {},
                      ),
                    ],
                    previewBuilder: (_) => const SizedBox(
                      key: ValueKey('landscape_preview_box'),
                      width: 240,
                      height: 201,
                      child: Center(child: Text('Landscape Preview')),
                    ),
                    child: const SizedBox(
                      width: 200,
                      height: 44,
                      child: Center(child: Text('Bottom Landscape Trigger')),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Bottom Landscape Trigger')),
      );
      await tester.pump(const Duration(milliseconds: 800));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Landscape Preview'), findsOneWidget);
      expect(find.text('Copy'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);

      // Preview anchors at bottomSafe - previewHeight (377 - 201 = 176) so the
      // action platter above gets the maximum possible visible height.
      final previewRect =
          tester.getRect(find.byKey(const ValueKey('landscape_preview_box')));
      expect(previewRect.top, closeTo(176.0, 1.0));
      expect(previewRect.bottom, closeTo(377.0, 1.0));

      final deleteRect = tester.getRect(find.text('Delete'));
      final pinRect = tester.getRect(find.text('Pin'));
      expect(deleteRect.bottom, lessThan(previewRect.top));
      expect(deleteRect.top, greaterThan(0.0));
      expect(pinRect.top, greaterThan(0.0));

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Landscape Preview'), findsNothing);
    });

    testWidgets(
        'wide previewBuilder on narrow 320x600 viewport opens without '
        'ArgumentError', (tester) async {
      tester.view.physicalSize = const Size(320, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoPageScaffold(
            child: Center(
              child: GlassContextMenu(
                actions: [
                  GlassContextMenuAction(
                    child: const Text('Open'),
                    onPressed: () {},
                  ),
                  GlassContextMenuAction(
                    child: const Text('Archive'),
                    onPressed: () {},
                  ),
                ],
                previewBuilder: (_) => const SizedBox(
                  width: 420,
                  height: 180,
                  child: Center(child: Text('Wide Preview')),
                ),
                child: const SizedBox(
                  width: 200,
                  height: 48,
                  child: Center(child: Text('Narrow Viewport Trigger')),
                ),
              ),
            ),
          ),
        ),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Narrow Viewport Trigger')),
      );
      await tester.pump(const Duration(milliseconds: 800));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Wide Preview'), findsOneWidget);
      expect(find.text('Open'), findsOneWidget);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Wide Preview'), findsNothing);
    });

    testWidgets(
        'ultra-narrow 24x600 viewport opens and dismisses with custom preview without NaN or Infinity',
        (tester) async {
      tester.view.physicalSize = const Size(24, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoPageScaffold(
            child: Center(
              child: GlassContextMenu(
                actions: [
                  GlassContextMenuAction(
                    child: const Text('Go'),
                    onPressed: () {},
                  ),
                ],
                previewBuilder: (_) => const SizedBox(
                  width: 120,
                  height: 80,
                  child: ColoredBox(color: CupertinoColors.systemBlue),
                ),
                child: const SizedBox(
                  key: ValueKey('tiny_viewport_trigger'),
                  width: 20,
                  height: 44,
                  child: ColoredBox(color: CupertinoColors.systemGrey),
                ),
              ),
            ),
          ),
        ),
      );

      // Open via secondary tap (exercises Stage 2 open previewScale with previewWidth == 0.0).
      await tester.tap(
        find.byKey(const ValueKey('tiny_viewport_trigger')),
        buttons: kSecondaryMouseButton,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Dismiss by tapping outside (exercises dismissing previewScale with previewWidth == 0.0).
      await tester.tapAt(const Offset(2, 10));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}

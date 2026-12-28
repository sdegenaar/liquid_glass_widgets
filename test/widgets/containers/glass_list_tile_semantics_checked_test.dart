import 'dart:ui' show CheckedState, PointerDeviceKind, Tristate;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/renderer/glass_materialize_scope.dart';

/// A row that is one choice among several (a checkmark list) must tell a
/// screen reader which row is chosen. macOS gives `button` its role before
/// radio button and reports no selected state, so the row reads as a plain
/// button there unless it is a radio button with a checked state.
void main() {
  Widget options({required bool? lightChecked, VoidCallback? onLightTap}) =>
      CupertinoApp(
        home: CupertinoPageScaffold(
          child: ListView(
            children: [
              GlassListTile(
                title: const Text('Light'),
                onTap: onLightTap ?? () {},
                semanticsChecked: lightChecked,
              ),
              GlassListTile(
                title: const Text('Dark'),
                onTap: () {},
                semanticsChecked: lightChecked == null ? null : !lightChecked,
              ),
            ],
          ),
        ),
      );

  SemanticsData row(WidgetTester tester, String title) =>
      tester.getSemantics(find.bySemanticsLabel(title)).getSemanticsData();

  group('GlassListTile.semanticsChecked', () {
    testWidgets('a checked row is a checked radio button, not a button',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(options(lightChecked: true));

      final light = row(tester, 'Light');
      expect(light.flagsCollection.isButton, isFalse);
      expect(light.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(light.flagsCollection.isChecked, CheckedState.isTrue);
      expect(light.hasAction(SemanticsAction.tap), isTrue);

      final dark = row(tester, 'Dark');
      expect(dark.flagsCollection.isButton, isFalse);
      expect(dark.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
      expect(dark.flagsCollection.isChecked, CheckedState.isFalse);
      expect(dark.hasAction(SemanticsAction.tap), isTrue);
      semantics.dispose();
    });

    testWidgets(
        'on Apple platforms the checked row is also selected, as Flutter '
        'radios are', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(options(lightChecked: true));

      // iOS reads no checked state from a radio button (it reads a button),
      // and announces the selected trait instead.
      expect(row(tester, 'Light').flagsCollection.isSelected, Tristate.isTrue);
      expect(row(tester, 'Dark').flagsCollection.isSelected, Tristate.isFalse);
      semantics.dispose();
    },
        variant: const TargetPlatformVariant(
            {TargetPlatform.iOS, TargetPlatform.macOS}));

    testWidgets('elsewhere the checked state alone is reported',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(options(lightChecked: true));

      expect(row(tester, 'Light').flagsCollection.isSelected, Tristate.none);
      expect(row(tester, 'Dark').flagsCollection.isSelected, Tristate.none);
      semantics.dispose();
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('a tap still reaches onTap', (tester) async {
      var taps = 0;
      await tester
          .pumpWidget(options(lightChecked: false, onLightTap: () => taps++));

      await tester.tap(find.text('Light'));
      await tester.pump();
      expect(taps, 1);
    });

    testWidgets('null (the default) keeps the button', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(options(lightChecked: null));

      final light = row(tester, 'Light');
      expect(light.flagsCollection.isButton, isTrue);
      expect(light.flagsCollection.isInMutuallyExclusiveGroup, isFalse);
      expect(light.flagsCollection.isChecked, CheckedState.none);
      expect(light.flagsCollection.isSelected, Tristate.none);
      semantics.dispose();
    });

    testWidgets(
        'semanticsMutuallyExclusive: false exposes checkbox semantics on all '
        'platforms', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoPageScaffold(
            child: ListView(
              children: [
                GlassListTile(
                  title: const Text('Subscribe'),
                  onTap: () {},
                  semanticsChecked: true,
                  semanticsMutuallyExclusive: false,
                ),
                GlassListTile(
                  title: const Text('Marketing'),
                  onTap: () {},
                  semanticsChecked: false,
                  semanticsMutuallyExclusive: false,
                ),
              ],
            ),
          ),
        ),
      );

      final sub = row(tester, 'Subscribe');
      expect(sub.flagsCollection.isButton, isFalse);
      expect(sub.flagsCollection.isInMutuallyExclusiveGroup, isFalse);
      expect(sub.flagsCollection.isChecked, CheckedState.isTrue);
      expect(sub.flagsCollection.isSelected, Tristate.none);
      expect(sub.hasAction(SemanticsAction.tap), isTrue);

      final marketing = row(tester, 'Marketing');
      expect(marketing.flagsCollection.isButton, isFalse);
      expect(marketing.flagsCollection.isInMutuallyExclusiveGroup, isFalse);
      expect(marketing.flagsCollection.isChecked, CheckedState.isFalse);
      expect(marketing.flagsCollection.isSelected, Tristate.none);
      semantics.dispose();
    },
        variant: const TargetPlatformVariant({
          TargetPlatform.iOS,
          TargetPlatform.macOS,
          TargetPlatform.android
        }));
  });

  group('GlassListTile.semanticsLink', () {
    testWidgets('sets isLink: true and isButton: false', (tester) async {
      final semantics = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoPageScaffold(
            child: ListView(
              children: [
                GlassListTile(
                  title: const Text('Terms of Service'),
                  onTap: () => taps++,
                  semanticsLink: true,
                ),
              ],
            ),
          ),
        ),
      );

      final link = row(tester, 'Terms of Service');
      expect(link.flagsCollection.isLink, isTrue);
      expect(link.flagsCollection.isButton, isFalse);
      expect(link.hasAction(SemanticsAction.tap), isTrue);

      await tester.tap(find.text('Terms of Service'));
      await tester.pump();
      expect(taps, 1);
      semantics.dispose();
    },
        variant: const TargetPlatformVariant({
          TargetPlatform.iOS,
          TargetPlatform.macOS,
          TargetPlatform.android
        }));
    test('asserts when both semanticsLink and semanticsChecked are set', () {
      expect(
        () => GlassListTile(
          title: const Text('Invalid'),
          semanticsLink: true,
          semanticsChecked: true,
        ),
        throwsAssertionError,
      );
      expect(
        () => GlassListTile.standalone(
          title: const Text('Invalid Standalone'),
          semanticsLink: true,
          semanticsChecked: false,
        ),
        throwsAssertionError,
      );
    });
  });

  group('GlassListTile.enabled', () {
    testWidgets(
        'disabling mid-press keeps stable child State, dims to 0.4, blocks '
        'activation, and reports disabled semantics', (tester) async {
      final semantics = tester.ensureSemantics();
      var initCount = 0;
      var taps = 0;
      var longPresses = 0;
      final enabled = ValueNotifier<bool>(true);
      addTearDown(enabled.dispose);

      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoPageScaffold(
            child: ListView(
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: enabled,
                  builder: (_, isEnabled, __) => GlassListTile(
                    title: const Text('Sync Now'),
                    trailing: _StateCounter(onInit: () => initCount++),
                    enabled: isEnabled,
                    onTap: () => taps++,
                    onLongPress: () => longPresses++,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      expect(initCount, 1);
      final opacityFinder = find.descendant(
        of: find.byType(GlassListTile),
        matching: find.byType(GlassControlledOpacity),
      );
      expect(tester.widget<GlassControlledOpacity>(opacityFinder).opacity, 1.0);
      expect(
          row(tester, 'Sync Now').flagsCollection.isEnabled, Tristate.isTrue);

      // Start pressing the tile, then disable mid-press.
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Sync Now')),
        kind: PointerDeviceKind.touch,
      );
      await tester.pump(const Duration(milliseconds: 50));

      enabled.value = false;
      await tester.pumpAndSettle();

      await gesture.up();
      await tester.pumpAndSettle();

      expect(initCount, 1, reason: 'Child State must survive enabled toggle');
      expect(taps, 0, reason: 'Mid-press disable must not fire onTap');
      expect(longPresses, 0);
      expect(tester.widget<GlassControlledOpacity>(opacityFinder).opacity, 0.4);

      final disabledData = row(tester, 'Sync Now');
      expect(disabledData.flagsCollection.isEnabled, Tristate.isFalse);
      expect(disabledData.hasAction(SemanticsAction.tap), isFalse);
      expect(disabledData.hasAction(SemanticsAction.longPress), isFalse);

      // Subsequent taps and keyboard activation must not fire while disabled.
      await tester.tap(find.text('Sync Now'));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(taps, 0);

      // Re-enabling preserves State and restores interactivity and full opacity.
      enabled.value = true;
      await tester.pumpAndSettle();

      expect(initCount, 1, reason: 'Child State must survive re-enabling');
      expect(tester.widget<GlassControlledOpacity>(opacityFinder).opacity, 1.0);
      expect(
          row(tester, 'Sync Now').flagsCollection.isEnabled, Tristate.isTrue);

      await tester.tap(find.text('Sync Now'));
      await tester.pump();
      expect(taps, 1);
      semantics.dispose();
    });

    testWidgets(
        'non-interactive disabled row dims to 0.4, reports disabled and '
        'checked semantics, and preserves State across toggles',
        (tester) async {
      final semantics = tester.ensureSemantics();
      var initCount = 0;
      final enabled = ValueNotifier<bool>(false);
      addTearDown(enabled.dispose);

      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoPageScaffold(
            child: ListView(
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: enabled,
                  builder: (_, isEnabled, __) => GlassListTile(
                    title: const Text('System Default'),
                    trailing: _StateCounter(onInit: () => initCount++),
                    enabled: isEnabled,
                    semanticsChecked: true,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      expect(initCount, 1);
      final opacityFinder = find.descendant(
        of: find.byType(GlassListTile),
        matching: find.byType(GlassControlledOpacity),
      );
      expect(tester.widget<GlassControlledOpacity>(opacityFinder).opacity, 0.4);

      final data = row(tester, 'System Default');
      expect(data.flagsCollection.isEnabled, Tristate.isFalse);
      expect(data.flagsCollection.isChecked, CheckedState.isTrue);
      expect(data.flagsCollection.isInMutuallyExclusiveGroup, isTrue);

      enabled.value = true;
      await tester.pumpAndSettle();

      expect(initCount, 1);
      expect(tester.widget<GlassControlledOpacity>(opacityFinder).opacity, 1.0);
      semantics.dispose();
    });

    testWidgets(
        'enabled tile has no RenderOpacity forcing alwaysNeedsCompositing and '
        'standalone disabled tile dims content inside AdaptiveGlass',
        (tester) async {
      final enabled = ValueNotifier<bool>(true);
      addTearDown(enabled.dispose);

      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoPageScaffold(
            child: ListView(
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: enabled,
                  builder: (_, isEnabled, __) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GlassListTile(
                        key: const ValueKey('grouped'),
                        title: const Text('Grouped Row'),
                        enabled: isEnabled,
                        onTap: () {},
                      ),
                      GlassListTile.standalone(
                        key: const ValueKey('standalone'),
                        title: const Text('Standalone Row'),
                        enabled: isEnabled,
                        onTap: () {},
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Enabled grouped and standalone rows must not have any RenderOpacity
      // with alwaysNeedsCompositing == true.
      for (final tileKey in const [
        ValueKey('grouped'),
        ValueKey('standalone'),
      ]) {
        final root = tester.renderObject(find.byKey(tileKey));
        final compositingOpacities = <RenderOpacity>[];
        void visit(RenderObject ro) {
          // ignore: invalid_use_of_protected_member
          if (ro is RenderOpacity && ro.alwaysNeedsCompositing) {
            compositingOpacities.add(ro);
          }
          ro.visitChildren(visit);
        }

        visit(root);
        expect(
          compositingOpacities,
          isEmpty,
          reason:
              'Enabled $tileKey must not force a compositing boundary via RenderOpacity.',
        );
      }

      // Disable both tiles.
      enabled.value = false;
      await tester.pumpAndSettle();

      final standaloneFinder = find.byKey(const ValueKey('standalone'));
      final adaptiveGlassFinder = find.descendant(
        of: standaloneFinder,
        matching: find.byType(AdaptiveGlass),
      );
      expect(adaptiveGlassFinder, findsOneWidget);

      // AdaptiveGlass must NOT have an Opacity or GlassControlledOpacity
      // ancestor (a saveLayer above AdaptiveGlass breaks Impeller glass).
      expect(
        find.ancestor(
          of: adaptiveGlassFinder,
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );
      expect(
        find.ancestor(
          of: adaptiveGlassFinder,
          matching: find.byType(GlassControlledOpacity),
        ),
        findsNothing,
      );

      // Instead, interior content inside AdaptiveGlass is dimmed to 0.4
      // (AdaptiveGlass itself may also mount an internal 1.0 wrapper).
      final interiorOpacityFinder = find.descendant(
        of: adaptiveGlassFinder,
        matching: find.byWidgetPredicate(
          (w) => w is GlassControlledOpacity && w.opacity == 0.4,
        ),
      );
      expect(interiorOpacityFinder, findsOneWidget);
    });

    testWidgets(
        'enabled: false disables swipe actions, context menu, and edit-mode '
        'interactions', (tester) async {
      var swipeTriggered = 0;
      var menuOpened = 0;
      var selectedToggled = 0;
      var deleted = 0;
      var inserted = 0;

      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoPageScaffold(
            child: ListView(
              children: [
                GlassListTile(
                  title: const Text('Locked Row'),
                  enabled: false,
                  onTap: () {},
                  trailingSwipeActions: [
                    GlassSwipeAction(
                      label: const Text('Delete'),
                      icon: const Icon(CupertinoIcons.trash),
                      onTap: () => swipeTriggered++,
                    ),
                  ],
                  contextMenuActions: [
                    GlassContextMenuAction(
                      child: const Text('Inspect'),
                      onPressed: () => menuOpened++,
                    ),
                  ],
                ),
                GlassListTile(
                  title: const Text('Locked Edit Delete Row'),
                  enabled: false,
                  isEditing: true,
                  canDelete: true,
                  canSelect: true,
                  canReorder: true,
                  reorderIndex: 0,
                  onDelete: () => deleted++,
                  onSelectedChanged: (_) => selectedToggled++,
                ),
                GlassListTile(
                  title: const Text('Locked Edit Insert Row'),
                  enabled: false,
                  isEditing: true,
                  canInsert: true,
                  onInsert: () => inserted++,
                ),
              ],
            ),
          ),
        ),
      );

      // 1. Swipe actions are disabled on the disabled tile.
      final swipeWidget = tester.widget<GlassSwipeActions>(
        find.byType(GlassSwipeActions),
      );
      expect(swipeWidget.enabled, isFalse);
      await tester.drag(find.text('Locked Row'), const Offset(-200, 0));
      await tester.pumpAndSettle();
      expect(swipeTriggered, 0);

      // 2. Context menu does not open on long press while disabled.
      final contextMenu = tester.widget<GlassContextMenu>(
        find.byType(GlassContextMenu),
      );
      expect(contextMenu.enabled, isFalse);
      final hold = await tester.startGesture(
        tester.getCenter(find.text('Locked Row')),
      );
      await tester.pump(const Duration(milliseconds: 800));
      await hold.up();
      await tester.pumpAndSettle();
      expect(find.text('Inspect'), findsNothing);
      expect(menuOpened, 0);

      // 3. Edit-mode badges, selection, and reorder are blocked while disabled.
      await tester.tap(find.byIcon(CupertinoIcons.minus_circle_fill));
      await tester.pumpAndSettle();
      expect(find.text('Delete'), findsNothing);
      expect(deleted, 0);

      await tester.tap(find.byIcon(CupertinoIcons.circle));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Locked Edit Delete Row'));
      await tester.pumpAndSettle();
      expect(selectedToggled, 0);

      await tester.tap(find.byIcon(CupertinoIcons.plus_circle_fill));
      await tester.pumpAndSettle();
      expect(inserted, 0);
    });

    testWidgets(
        'disabling tile mid-delete animation cancels removal without invoking '
        'onDelete or leaving a zero-height zombie row', (tester) async {
      var deleted = 0;
      final enabled = ValueNotifier<bool>(true);
      addTearDown(enabled.dispose);

      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoPageScaffold(
            child: ListView(
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: enabled,
                  builder: (_, isEnabled, __) => GlassListTile(
                    title: const Text('Deleting Row'),
                    enabled: isEnabled,
                    isEditing: true,
                    canDelete: true,
                    onDelete: () => deleted++,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      final initialHeight = tester.getSize(find.byType(GlassListTile)).height;
      expect(initialHeight, greaterThan(0));

      // Reveal the Delete confirmation button.
      await tester.tap(find.byIcon(CupertinoIcons.minus_circle_fill));
      await tester.pumpAndSettle();
      expect(find.text('Delete'), findsOneWidget);

      // Start the 280 ms removal animation, then disable halfway through.
      await tester.tap(find.text('Delete'));
      await tester.pump(const Duration(milliseconds: 100));
      enabled.value = false;
      await tester.pumpAndSettle();

      expect(deleted, 0);
      expect(
        tester.getSize(find.byType(GlassListTile)).height,
        initialHeight,
        reason: 'Disabling mid-delete must reset removal height, not collapse '
            'the row to 0 height.',
      );
      final opacityFinder = find.descendant(
        of: find.byType(GlassListTile),
        matching: find.byType(GlassControlledOpacity),
      );
      expect(tester.widget<GlassControlledOpacity>(opacityFinder).opacity, 0.4);
      expect(
        find.descendant(
          of: find.byType(GlassListTile),
          matching: find.byType(Opacity),
        ),
        findsNothing,
      );

      // Re-enabling keeps the row visible at full height and full opacity.
      enabled.value = true;
      await tester.pumpAndSettle();

      expect(deleted, 0);
      expect(tester.getSize(find.byType(GlassListTile)).height, initialHeight);
      expect(tester.widget<GlassControlledOpacity>(opacityFinder).opacity, 1.0);
      expect(find.text('Deleting Row'), findsOneWidget);
    });
  });
}

class _StateCounter extends StatefulWidget {
  const _StateCounter({required this.onInit});

  final VoidCallback onInit;

  @override
  State<_StateCounter> createState() => _StateCounterState();
}

class _StateCounterState extends State<_StateCounter> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => const SizedBox(width: 16, height: 16);
}

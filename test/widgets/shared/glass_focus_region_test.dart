import 'dart:ui' show CheckedState, PointerDeviceKind;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/widgets/shared/glass_focus_region.dart';

void main() {
  group(
      'Issue #684 — GlassFocusRegion preserves child element across ring flips',
      () {
    tearDown(() {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic;
    });

    testWidgets(
      'GlassSearchBar clear button fires on the first touch tap after hardware '
      'keyboard input',
      (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: TargetPlatform.iOS),
            home: Scaffold(
              body: Center(child: GlassSearchBar(controller: controller)),
            ),
          ),
        );

        await tester.tap(find.byType(EditableText));
        await tester.pump();
        // Switches FocusManager.highlightMode to traditional so the ring shows.
        await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
        tester.testTextInput.enterText('pie');
        await tester.pumpAndSettle();

        final clearFinder = find.byIcon(CupertinoIcons.clear_circled_solid);
        expect(clearFinder, findsOneWidget);

        // Simulate a real device touch where a frame elapses between down and
        // up: pointer-down flips highlightMode to touch and hides the ring.
        final finger = await tester.startGesture(
          tester.getCenter(clearFinder),
          kind: PointerDeviceKind.touch,
        );
        await tester.pump(const Duration(milliseconds: 80));
        await finger.up();
        await tester.pumpAndSettle();

        expect(
          controller.text,
          isEmpty,
          reason: 'First touch tap on the clear button after keyboard input '
              'must not be dropped when the focus ring hides.',
        );
      },
    );

    testWidgets(
      'GlassButton fires on the first touch tap after keyboard focus ring '
      'hides in interactive mode',
      (tester) async {
        var tapCount = 0;
        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: TargetPlatform.iOS),
            home: Scaffold(
              body: Center(
                child: AdaptiveLiquidGlassLayer(
                  child: GlassButton(
                    icon: const Icon(CupertinoIcons.checkmark),
                    label: 'Confirm',
                    focusNode: focusNode,
                    onTap: () => tapCount++,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // Enter traditional keyboard highlight mode via a key event and focus.
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        focusNode.requestFocus();
        await tester.pumpAndSettle();

        // Touch down -> frame -> touch up must not dispose the recognizer.
        final finger = await tester.startGesture(
          tester.getCenter(find.byType(GlassButton)),
          kind: PointerDeviceKind.touch,
        );
        await tester.pump(const Duration(milliseconds: 80));
        await finger.up();
        await tester.pumpAndSettle();

        expect(
          tapCount,
          equals(1),
          reason: 'First touch tap on a keyboard-focused GlassButton must fire '
              'without remounting its gesture recognizer.',
        );
      },
    );

    testWidgets(
      'preserves child State identity and tight constraints across focus '
      'ring show/hide transitions',
      (tester) async {
        var initCount = 0;
        BoxConstraints? lastConstraints;
        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);

        await tester.pumpWidget(
          CupertinoApp(
            home: Center(
              child: SizedBox(
                width: 180,
                height: 48,
                child: GlassFocusRegion.observe(
                  focusNode: focusNode,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                  child: Focus(
                    focusNode: focusNode,
                    child: _StateProbe(
                      onInit: () => initCount++,
                      onLayout: (c) => lastConstraints = c,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(initCount, equals(1));
        expect(
            lastConstraints, equals(BoxConstraints.tight(const Size(180, 48))));
        expect(
          find.descendant(
            of: find.byType(GlassFocusRegion),
            matching: find.byType(CustomPaint),
          ),
          findsNothing,
          reason: 'Focus ring CustomPaint must stay unmounted while unfocused.',
        );

        // Show focus ring.
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTraditional;
        focusNode.requestFocus();
        await tester.pumpAndSettle();

        expect(initCount, equals(1), reason: 'Child must not remount on show.');
        expect(
            lastConstraints, equals(BoxConstraints.tight(const Size(180, 48))));
        expect(
          find.descendant(
            of: find.byType(GlassFocusRegion),
            matching: find.byType(CustomPaint),
          ),
          findsOneWidget,
        );

        // Hide focus ring.
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTouch;
        await tester.pumpAndSettle();

        expect(initCount, equals(1), reason: 'Child must not remount on hide.');
        expect(
            lastConstraints, equals(BoxConstraints.tight(const Size(180, 48))));
        expect(
          find.descendant(
            of: find.byType(GlassFocusRegion),
            matching: find.byType(CustomPaint),
          ),
          findsNothing,
        );
      },
    );
  });

  group('GlassFocusRegion link and checkbox semantics', () {
    testWidgets('isLink emits link without button role even if isButton is set',
        (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        CupertinoApp(
          home: GlassFocusRegion(
            enabled: true,
            isButton: true,
            isLink: true,
            semanticOnTap: () {},
            child: const Text('Privacy Policy'),
          ),
        ),
      );

      final data = tester
          .getSemantics(find.bySemanticsLabel('Privacy Policy'))
          .getSemanticsData();
      expect(data.flagsCollection.isLink, isTrue);
      expect(data.flagsCollection.isButton, isFalse);
      handle.dispose();
    });

    testWidgets(
        'mutuallyExclusiveChecked: false emits checkbox semantics without '
        'mutually exclusive group', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        CupertinoApp(
          home: GlassFocusRegion(
            enabled: true,
            isButton: true,
            checked: true,
            mutuallyExclusiveChecked: false,
            semanticOnTap: () {},
            child: const Text('Remember me'),
          ),
        ),
      );

      final data = tester
          .getSemantics(find.bySemanticsLabel('Remember me'))
          .getSemanticsData();
      expect(data.flagsCollection.isButton, isFalse);
      expect(data.flagsCollection.isChecked, CheckedState.isTrue);
      expect(data.flagsCollection.isInMutuallyExclusiveGroup, isFalse);
      handle.dispose();
    });

    testWidgets(
        'disabled region omits semantic tap, longPress, increase, and decrease '
        'actions', (tester) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          CupertinoApp(
            home: GlassFocusRegion(
              enabled: false,
              isButton: true,
              semanticOnTap: () {},
              semanticOnLongPress: () {},
              semanticOnIncrease: () {},
              semanticOnDecrease: () {},
              child: const Text('Disabled Control'),
            ),
          ),
        );

        final data = tester
            .getSemantics(find.bySemanticsLabel('Disabled Control'))
            .getSemanticsData();
        expect(data.hasAction(SemanticsAction.tap), isFalse);
        expect(data.hasAction(SemanticsAction.longPress), isFalse);
        expect(data.hasAction(SemanticsAction.increase), isFalse);
        expect(data.hasAction(SemanticsAction.decrease), isFalse);
      } finally {
        handle.dispose();
      }
    });

    testWidgets(
        'canRequestFocus: false preserves child State and clears hover when '
        'disabled mid-hover', (tester) async {
      var initCount = 0;
      final enabled = ValueNotifier<bool>(true);
      final isHovered = ValueNotifier<bool>(false);
      addTearDown(enabled.dispose);
      addTearDown(isHovered.dispose);

      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: SizedBox(
              width: 120,
              height: 44,
              child: ValueListenableBuilder<bool>(
                valueListenable: enabled,
                builder: (_, isEnabled, __) => GlassFocusRegion(
                  enabled: isEnabled,
                  canRequestFocus: false,
                  isHoveredNotifier: isHovered,
                  child: _StateProbe(
                    onInit: () => initCount++,
                    onLayout: (_) {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(initCount, 1);
      expect(isHovered.value, isFalse);

      // Hover with a mouse pointer over the non-focusable region.
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await tester.pump();
      await mouse.moveTo(tester.getCenter(find.byType(GlassFocusRegion)));
      await tester.pump();
      expect(isHovered.value, isTrue);

      // Disable while hovered: child State must survive and hover must reset.
      enabled.value = false;
      await tester.pump();
      expect(
        initCount,
        1,
        reason: 'Disabling a canRequestFocus: false region must not unmount '
            'its child subtree.',
      );
      expect(
        isHovered.value,
        isFalse,
        reason: 'Hover notifier must reset when disabled mid-hover.',
      );

      // Re-enabling under the stationary cursor keeps child State intact and
      // immediately restores hover.
      enabled.value = true;
      await tester.pump();
      expect(initCount, 1);
      expect(
        isHovered.value,
        isTrue,
        reason: 'Re-enabling under a stationary pointer must restore hover.',
      );

      // Moving the pointer out clears hover again.
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      expect(isHovered.value, isFalse);
    });

    testWidgets(
        'canRequestFocus: true drives hover normally via '
        'FocusableActionDetector', (tester) async {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(
        () => FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic,
      );
      final enabled = ValueNotifier<bool>(true);
      final isHovered = ValueNotifier<bool>(false);
      addTearDown(enabled.dispose);
      addTearDown(isHovered.dispose);

      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: SizedBox(
              width: 120,
              height: 44,
              child: ValueListenableBuilder<bool>(
                valueListenable: enabled,
                builder: (_, isEnabled, __) => GlassFocusRegion(
                  enabled: isEnabled,
                  canRequestFocus: true,
                  isHoveredNotifier: isHovered,
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await tester.pump();

      await mouse.moveTo(tester.getCenter(find.byType(GlassFocusRegion)));
      await tester.pump();
      expect(isHovered.value, isTrue);

      enabled.value = false;
      await tester.pump();
      expect(isHovered.value, isFalse);

      await mouse.moveTo(Offset.zero);
      await tester.pump();
      enabled.value = true;
      await tester.pump();
      await mouse.moveTo(tester.getCenter(find.byType(GlassFocusRegion)));
      await tester.pump();
      expect(isHovered.value, isTrue);
    });

    testWidgets(
        'flipping canRequestFocus true -> false under a stationary cursor '
        'keeps hover active and clears on exit', (tester) async {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(
        () => FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic,
      );
      var initCount = 0;
      final canRequestFocus = ValueNotifier<bool>(true);
      final isHovered = ValueNotifier<bool>(false);
      addTearDown(canRequestFocus.dispose);
      addTearDown(isHovered.dispose);

      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: SizedBox(
              width: 120,
              height: 44,
              child: ValueListenableBuilder<bool>(
                valueListenable: canRequestFocus,
                builder: (_, focusable, __) => GlassFocusRegion(
                  enabled: true,
                  canRequestFocus: focusable,
                  isHoveredNotifier: isHovered,
                  child: _StateProbe(
                    onInit: () => initCount++,
                    onLayout: (_) {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(initCount, 1);
      expect(isHovered.value, isFalse);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await tester.pump();

      await mouse.moveTo(tester.getCenter(find.byType(GlassFocusRegion)));
      await tester.pump();
      expect(isHovered.value, isTrue);

      // Flip canRequestFocus true -> false while the cursor stays inside.
      canRequestFocus.value = false;
      await tester.pump();
      expect(initCount, 1);
      expect(
        isHovered.value,
        isTrue,
        reason: 'FocusableActionDetector.onShowHoverHighlight(false) must not '
            'clobber hover when canRequestFocus flips true -> false under a '
            'stationary cursor.',
      );

      // Flip canRequestFocus false -> true while the cursor stays inside:
      // must keep hover true without a spurious false flicker.
      final hoverLog = <bool>[];
      void recordHover() => hoverLog.add(isHovered.value);
      isHovered.addListener(recordHover);
      addTearDown(() => isHovered.removeListener(recordHover));

      canRequestFocus.value = true;
      await tester.pump();
      expect(initCount, 1);
      expect(isHovered.value, isTrue);
      expect(
        hoverLog,
        isNot(contains(false)),
        reason: 'Flipping canRequestFocus false -> true under a stationary '
            'cursor must not flicker hover to false.',
      );

      // Moving the cursor out must reset hover to false.
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      expect(isHovered.value, isFalse);
    });

    test('asserts when both isLink and checked are set', () {
      expect(
        () => GlassFocusRegion(
          enabled: true,
          isLink: true,
          checked: true,
          child: const Text('Invalid'),
        ),
        throwsAssertionError,
      );
    });
  });
}

class _StateProbe extends StatefulWidget {
  const _StateProbe({required this.onInit, required this.onLayout});

  final VoidCallback onInit;
  final ValueChanged<BoxConstraints> onLayout;

  @override
  State<_StateProbe> createState() => _StateProbeState();
}

class _StateProbeState extends State<_StateProbe> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        widget.onLayout(constraints);
        return const SizedBox.shrink();
      },
    );
  }
}

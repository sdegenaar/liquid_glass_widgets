import 'dart:ui' show CheckedState, PointerDeviceKind, Tristate;

import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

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
        matching: find.byType(Opacity),
      );
      expect(tester.widget<Opacity>(opacityFinder).opacity, 1.0);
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
      expect(tester.widget<Opacity>(opacityFinder).opacity, 0.4);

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
      expect(tester.widget<Opacity>(opacityFinder).opacity, 1.0);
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
        matching: find.byType(Opacity),
      );
      expect(tester.widget<Opacity>(opacityFinder).opacity, 0.4);

      final data = row(tester, 'System Default');
      expect(data.flagsCollection.isEnabled, Tristate.isFalse);
      expect(data.flagsCollection.isChecked, CheckedState.isTrue);
      expect(data.flagsCollection.isInMutuallyExclusiveGroup, isTrue);

      enabled.value = true;
      await tester.pumpAndSettle();

      expect(initCount, 1);
      expect(tester.widget<Opacity>(opacityFinder).opacity, 1.0);
      semantics.dispose();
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

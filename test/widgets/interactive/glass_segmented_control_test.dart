// ignore: unnecessary_import
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/widgets/interactive/segmented_control_internal.dart';
import 'package:liquid_glass_widgets/src/widgets/surfaces/lens_content_warp.dart';
import 'package:liquid_glass_widgets/widgets/shared/glass_effect.dart';

import '../../shared/test_helpers.dart';

void main() {
  group('GlassSegmentedControl', () {
    testWidgets('can be instantiated with required parameters', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: GlassSegmentedControl(
            segments: [
              GlassSegment(label: 'One'),
              GlassSegment(label: 'Two'),
              GlassSegment(label: 'Three')
            ],
            selectedIndex: 0,
            onSegmentSelected: (_) {},
            useOwnLayer: true,
          ),
        ),
      );

      expect(find.byType(GlassSegmentedControl), findsOneWidget);
      expect(find.text('One'), findsOneWidget);
      expect(find.text('Two'), findsOneWidget);
      expect(find.text('Three'), findsOneWidget);
    });

    testWidgets('displays all segments', (tester) async {
      const segments = <GlassSegment>[
        GlassSegment(label: 'Daily'),
        GlassSegment(label: 'Weekly'),
        GlassSegment(label: 'Monthly')
      ];

      await tester.pumpWidget(
        createTestApp(
          child: GlassSegmentedControl(
            segments: segments,
            selectedIndex: 0,
            onSegmentSelected: (_) {},
            useOwnLayer: true,
          ),
        ),
      );

      for (final segment in segments) {
        expect(find.text(segment.label!), findsOneWidget);
      }
    });

    testWidgets('calls onSegmentSelected when tapping a segment',
        (tester) async {
      var selectedIndex = 0;

      await tester.pumpWidget(
        createTestApp(
          child: GlassSegmentedControl(
            segments: [
              GlassSegment(label: 'One'),
              GlassSegment(label: 'Two'),
              GlassSegment(label: 'Three')
            ],
            selectedIndex: selectedIndex,
            onSegmentSelected: (index) => selectedIndex = index,
            useOwnLayer: true,
          ),
        ),
      );

      await tester.tap(find.text('Two'));
      await tester.pumpAndSettle();

      expect(selectedIndex, equals(1));
    });

    testWidgets('shows correct selected segment', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: GlassSegmentedControl(
            segments: [
              GlassSegment(label: 'Option A'),
              GlassSegment(label: 'Option B'),
              GlassSegment(label: 'Option C')
            ],
            selectedIndex: 1,
            onSegmentSelected: (_) {},
            useOwnLayer: true,
          ),
        ),
      );

      expect(find.byType(GlassSegmentedControl), findsOneWidget);
    });

    testWidgets('respects custom height', (tester) async {
      const customHeight = 40.0;

      await tester.pumpWidget(
        createTestApp(
          child: GlassSegmentedControl(
            segments: [GlassSegment(label: 'One'), GlassSegment(label: 'Two')],
            selectedIndex: 0,
            onSegmentSelected: (_) {},
            height: customHeight,
            useOwnLayer: true,
          ),
        ),
      );

      expect(find.byType(GlassSegmentedControl), findsOneWidget);
    });

    testWidgets('has proper semantics for each segment', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: GlassSegmentedControl(
            segments: [GlassSegment(label: 'One'), GlassSegment(label: 'Two')],
            selectedIndex: 0,
            onSegmentSelected: (_) {},
            useOwnLayer: true,
          ),
        ),
      );

      final semantics = tester.widgetList<Semantics>(
        find.descendant(
          of: find.byType(GlassSegmentedControl),
          matching: find.byType(Semantics),
        ),
      );

      expect(semantics.length, greaterThan(0));
      expect(
        semantics.any((s) => s.properties.button == true),
        isTrue,
      );
    });

    test('defaults are correct', () {
      final control = GlassSegmentedControl(
        segments: [GlassSegment(label: 'One'), GlassSegment(label: 'Two')],
        selectedIndex: 0,
        onSegmentSelected: (_) {},
      );

      expect(control.height, equals(32));
      expect(control.borderRadius, equals(GlassDefaults.capsuleRadius));
      expect(control.useOwnLayer, isFalse);
      expect(control.quality, isNull);
    });

    test('asserts minimum 2 segments', () {
      expect(
        () => GlassSegmentedControl(
          segments: [GlassSegment(label: 'One')],
          selectedIndex: 0,
          onSegmentSelected: (_) {},
        ),
        throwsAssertionError,
      );
    });

    test('asserts selectedIndex within bounds', () {
      expect(
        () => GlassSegmentedControl(
          segments: [GlassSegment(label: 'One'), GlassSegment(label: 'Two')],
          selectedIndex: 5,
          onSegmentSelected: (_) {},
        ),
        throwsAssertionError,
      );
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // Grouped mode (no useOwnLayer)
  // ──────────────────────────────────────────────────────────────────────────

  group('GlassSegmentedControl grouped mode', () {
    testWidgets('renders without own layer', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: GlassSegmentedControl(
            segments: [GlassSegment(label: 'A'), GlassSegment(label: 'B')],
            selectedIndex: 0,
            onSegmentSelected: (_) {},
          ),
        ),
      );
      expect(find.byType(GlassSegmentedControl), findsOneWidget);
    });

    testWidgets('tap fires onSegmentSelected in grouped mode', (tester) async {
      int? tapped;
      await tester.pumpWidget(
        createTestApp(
          child: GlassSegmentedControl(
            segments: [
              GlassSegment(label: 'X'),
              GlassSegment(label: 'Y'),
              GlassSegment(label: 'Z')
            ],
            selectedIndex: 0,
            onSegmentSelected: (i) => tapped = i,
          ),
        ),
      );
      // Tap on 'Z' (index 2)
      await tester.tap(find.text('Z').first);
      await tester.pumpAndSettle();
      expect(tapped, 2);
    });

    testWidgets('does not call onSegmentSelected when tapping already-selected',
        (tester) async {
      int callCount = 0;
      await tester.pumpWidget(
        createTestApp(
          child: GlassSegmentedControl(
            segments: [GlassSegment(label: 'A'), GlassSegment(label: 'B')],
            selectedIndex: 0,
            onSegmentSelected: (_) => callCount++,
          ),
        ),
      );
      await tester.tap(find.text('A').first);
      await tester.pump();
      expect(callCount, 0);
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // Drag interaction — state machine
  // ──────────────────────────────────────────────────────────────────────────

  group('GlassSegmentedControl drag interaction', () {
    testWidgets('horizontal drag triggers segment change', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: SizedBox(
            width: 300,
            child: GlassSegmentedControl(
              segments: [
                GlassSegment(label: 'P'),
                GlassSegment(label: 'Q'),
                GlassSegment(label: 'R')
              ],
              selectedIndex: 0,
              onSegmentSelected: (_) {},
            ),
          ),
        ),
      );

      final gesture = await tester
          .startGesture(tester.getCenter(find.byType(GlassSegmentedControl)));
      await tester.pump();
      await gesture.moveBy(const Offset(100, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      // lastSelected may or may not have changed depending on exact position;
      // the widget should at minimum not crash
      expect(find.byType(GlassSegmentedControl), findsOneWidget);
    });

    testWidgets('RTL drag right selects left logical segment', (tester) async {
      int selected = 2; // Start at logical right (physical left in RTL)
      await tester.pumpWidget(
        createTestApp(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              width: 300,
              child: GlassSegmentedControl(
                segments: [
                  GlassSegment(label: 'P'), // logical left, physical right
                  GlassSegment(label: 'Q'), // logical center, physical center
                  GlassSegment(label: 'R'), // logical right, physical left
                ],
                selectedIndex: selected,
                onSegmentSelected: (i) => selected = i,
              ),
            ),
          ),
        ),
      );

      // Start drag at center and fling to the right
      final center = tester.getCenter(find.byType(GlassSegmentedControl));
      await tester.flingFrom(center, const Offset(100, 0), 1000);
      await tester.pumpAndSettle();

      // Should have selected index 0 or 1 (logical left/center), definitely not 2.
      expect(selected, lessThan(2));
    });

    testWidgets('drag cancel snaps back without crash', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: SizedBox(
            width: 300,
            child: GlassSegmentedControl(
              segments: [
                GlassSegment(label: 'P'),
                GlassSegment(label: 'Q'),
                GlassSegment(label: 'R')
              ],
              selectedIndex: 1,
              onSegmentSelected: (_) {},
            ),
          ),
        ),
      );

      final gesture = await tester
          .startGesture(tester.getCenter(find.byType(GlassSegmentedControl)));
      await tester.pump();
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump();
      await gesture.cancel();
      await tester.pumpAndSettle();

      expect(find.byType(GlassSegmentedControl), findsOneWidget);
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // Custom styling properties
  // ──────────────────────────────────────────────────────────────────────────

  group('GlassSegmentedControl custom styling', () {
    testWidgets('custom selectedTextStyle is accepted', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: GlassSegmentedControl(
            segments: [GlassSegment(label: 'A'), GlassSegment(label: 'B')],
            selectedIndex: 0,
            onSegmentSelected: (_) {},
            selectedTextStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: Colors.amber,
            ),
          ),
        ),
      );
      expect(find.byType(GlassSegmentedControl), findsOneWidget);
    });

    testWidgets('custom unselectedTextStyle is accepted', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: GlassSegmentedControl(
            segments: [GlassSegment(label: 'A'), GlassSegment(label: 'B')],
            selectedIndex: 0,
            onSegmentSelected: (_) {},
            unselectedTextStyle: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w300,
              color: Colors.white38,
            ),
          ),
        ),
      );
      expect(find.byType(GlassSegmentedControl), findsOneWidget);
    });

    testWidgets('custom backgroundColor is accepted', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: GlassSegmentedControl(
            segments: [GlassSegment(label: 'A'), GlassSegment(label: 'B')],
            selectedIndex: 0,
            onSegmentSelected: (_) {},
            backgroundColor: Colors.purple.withValues(alpha: 0.2),
          ),
        ),
      );
      expect(find.byType(GlassSegmentedControl), findsOneWidget);
    });

    testWidgets('indicatorColor is accepted', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: GlassSegmentedControl(
            segments: [GlassSegment(label: 'A'), GlassSegment(label: 'B')],
            selectedIndex: 0,
            onSegmentSelected: (_) {},
            indicatorColor: Colors.green.withValues(alpha: 0.4),
          ),
        ),
      );
      expect(find.byType(GlassSegmentedControl), findsOneWidget);
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // Quality and glass settings
  // ──────────────────────────────────────────────────────────────────────────

  group('GlassSegmentedControl quality and glass settings', () {
    testWidgets('explicit GlassQuality.standard works', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: GlassSegmentedControl(
            segments: [GlassSegment(label: 'A'), GlassSegment(label: 'B')],
            selectedIndex: 0,
            onSegmentSelected: (_) {},
            quality: GlassQuality.standard,
          ),
        ),
      );
      expect(find.byType(GlassSegmentedControl), findsOneWidget);
    });

    testWidgets('explicit settings works with useOwnLayer', (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: GlassSegmentedControl(
            segments: [GlassSegment(label: 'A'), GlassSegment(label: 'B')],
            selectedIndex: 0,
            onSegmentSelected: (_) {},
            useOwnLayer: true,
            settings: const LiquidGlassSettings(thickness: 25),
          ),
        ),
      );
      expect(find.byType(GlassSegmentedControl), findsOneWidget);
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // selectedIndex update — triggers didUpdateWidget
  // ──────────────────────────────────────────────────────────────────────────

  group('GlassSegmentedControl didUpdateWidget', () {
    testWidgets('updates when selectedIndex changes externally',
        (tester) async {
      var index = 0;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => createTestApp(
            child: Column(
              children: [
                GlassSegmentedControl(
                  segments: [
                    GlassSegment(label: 'A'),
                    GlassSegment(label: 'B'),
                    GlassSegment(label: 'C')
                  ],
                  selectedIndex: index,
                  onSegmentSelected: (i) => setState(() => index = i),
                ),
                ElevatedButton(
                  onPressed: () => setState(() => index = 2),
                  child: const Text('Select C'),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('Select C'));
      await tester.pumpAndSettle();
      expect(index, 2);
    });

    testWidgets('segments count change updates alignment', (tester) async {
      var segments = [GlassSegment(label: 'A'), GlassSegment(label: 'B')];
      var selectedIndex = 0;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => createTestApp(
            child: Column(
              children: [
                GlassSegmentedControl(
                  segments: segments,
                  selectedIndex: selectedIndex,
                  onSegmentSelected: (i) => setState(() => selectedIndex = i),
                ),
                ElevatedButton(
                  onPressed: () => setState(() {
                    segments = [
                      GlassSegment(label: 'A'),
                      GlassSegment(label: 'B'),
                      GlassSegment(label: 'C')
                    ];
                    selectedIndex = 0;
                  }),
                  child: const Text('Add C'),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('Add C'));
      await tester.pumpAndSettle();

      expect(find.text('C'), findsWidgets);
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // Drag-cancel without prior drag (else branch — lines 519-521)
  // ──────────────────────────────────────────────────────────────────────────
  group('GlassSegmentedControl drag-cancel edge cases', () {
    testWidgets('cancel-without-drag snaps indicator back to selectedIndex',
        (tester) async {
      int selected = 0;
      await tester.pumpWidget(
        createTestApp(
          child: SizedBox(
            width: 300,
            child: GlassSegmentedControl(
              segments: [
                GlassSegment(label: 'A'),
                GlassSegment(label: 'B'),
                GlassSegment(label: 'C')
              ],
              selectedIndex: selected,
              onSegmentSelected: (i) => selected = i,
            ),
          ),
        ),
      );

      // Start a gesture but do NOT move — cancel immediately.
      // This exercises the `_isDragging == false` branch in _onDragCancel.
      final gesture = await tester
          .startGesture(tester.getCenter(find.byType(GlassSegmentedControl)));
      await tester.pump(const Duration(milliseconds: 10));
      await gesture.cancel();
      await tester.pump();

      expect(find.byType(GlassSegmentedControl), findsOneWidget);
      expect(selected, 0); // unchanged
    });

    testWidgets('drag then end fires onSegmentSelected when index changes',
        (tester) async {
      int? fired;
      await tester.pumpWidget(
        createTestApp(
          child: SizedBox(
            width: 300,
            child: GlassSegmentedControl(
              segments: [
                GlassSegment(label: 'X'),
                GlassSegment(label: 'Y'),
                GlassSegment(label: 'Z')
              ],
              selectedIndex: 0,
              onSegmentSelected: (i) => fired = i,
            ),
          ),
        ),
      );

      // Drag ~2/3 to the right to clearly land on segment 2 (index 2)
      await tester.drag(
        find.byType(GlassSegmentedControl),
        const Offset(200, 0),
      );
      await tester.pumpAndSettle();
      // onSegmentSelected should have been called
      expect(fired, isNotNull);
    });

    testWidgets('quality inherited from AdaptiveLiquidGlassLayer ancestor',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: AdaptiveLiquidGlassLayer(
            settings: const LiquidGlassSettings(thickness: 20),
            child: SizedBox(
              width: 300,
              child: GlassSegmentedControl(
                segments: [GlassSegment(label: 'A'), GlassSegment(label: 'B')],
                selectedIndex: 0,
                onSegmentSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GlassSegmentedControl), findsOneWidget);
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // Indicator Radius Tiers
  // ──────────────────────────────────────────────────────────────────────────

  group('GlassSegmentedControl 3-Tier Indicator Radius', () {
    testWidgets('Tier 1: capsule sentinel passes directly to indicator',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: GlassSegmentedControl(
            segments: [GlassSegment(label: 'A'), GlassSegment(label: 'B')],
            selectedIndex: 0,
            onSegmentSelected: (_) {},
            // Implicitly barBorderRadius is GlassDefaults.capsuleRadius
          ),
        ),
      );

      final indicator = tester.widget<AnimatedGlassIndicator>(
          find.byType(AnimatedGlassIndicator).first);
      expect(indicator.borderRadius, equals(GlassDefaults.capsuleRadius));
    });

    testWidgets('Tier 2: custom finite radius applies padding inset',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: GlassSegmentedControl(
            segments: [GlassSegment(label: 'A'), GlassSegment(label: 'B')],
            selectedIndex: 0,
            onSegmentSelected: (_) {},
            borderRadius: 16.0,
          ),
        ),
      );

      final indicator = tester.widget<AnimatedGlassIndicator>(
          find.byType(AnimatedGlassIndicator).first);
      // Outer 16.0 minus 2.0 padding = 14.0
      expect(indicator.borderRadius, equals(14.0));
    });

    testWidgets('Tier 3: explicit indicatorBorderRadius overrides everything',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: GlassSegmentedControl(
            segments: [GlassSegment(label: 'A'), GlassSegment(label: 'B')],
            selectedIndex: 0,
            onSegmentSelected: (_) {},
            borderRadius: GlassDefaults.capsuleRadius,
            indicatorBorderRadius: 8.0,
          ),
        ),
      );

      final indicator = tester.widget<AnimatedGlassIndicator>(
          find.byType(AnimatedGlassIndicator).first);
      expect(indicator.borderRadius, equals(8.0));
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // Accessibility & Focus
  // ──────────────────────────────────────────────────────────────────────────

  group('GlassSegmentedControl keyboard focus & accessibility', () {
    testWidgets('exposes semantics for segments', (tester) async {
      final handle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          createTestApp(
            child: GlassSegmentedControl(
              segments: [
                GlassSegment(label: 'Semantics A'),
                GlassSegment(label: 'Semantics B'),
              ],
              selectedIndex: 0,
              onSegmentSelected: (_) {},
            ),
          ),
        );

        final nodeA = tester.getSemantics(
          find.bySemanticsLabel('Semantics A').first,
        );
        // ignore: deprecated_member_use
        expect(nodeA.hasFlag(SemanticsFlag.isButton), true);
        // ignore: deprecated_member_use
        expect(nodeA.hasFlag(SemanticsFlag.isSelected), true);
        // ignore: deprecated_member_use
        expect(nodeA.hasFlag(SemanticsFlag.hasSelectedState), true);

        final nodeB = tester.getSemantics(
          find.bySemanticsLabel('Semantics B').first,
        );
        // ignore: deprecated_member_use
        expect(nodeB.hasFlag(SemanticsFlag.isButton), true);
        // ignore: deprecated_member_use
        expect(nodeB.hasFlag(SemanticsFlag.isSelected), false);
        // ignore: deprecated_member_use
        expect(nodeB.hasFlag(SemanticsFlag.hasSelectedState), true);
      } finally {
        handle.dispose();
      }
    });

    group('indicatorSettings blur neutralisation', () {
      testWidgets(
          'premium quality: indicatorSettings with blur > 0 resolves to effectiveBlur == 0 on indicator',
          (tester) async {
        await tester.pumpWidget(
          createTestApp(
            child: GlassSegmentedControl(
              segments: const [
                GlassSegment(label: 'Day'),
                GlassSegment(label: 'Week'),
              ],
              selectedIndex: 0,
              onSegmentSelected: (_) {},
              quality: GlassQuality.premium,
              indicatorSettings: const LiquidGlassSettings(blur: 20),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Press down to trigger active indicator lens bloom (thickness > 0.01)
        final gesture =
            await tester.startGesture(tester.getCenter(find.text('Day')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        final indicatorGlass = tester.widget<GlassEffect>(
          find.byType(GlassEffect).first,
        );
        expect(
          indicatorGlass.settings.effectiveBlur,
          0.0,
          reason: 'Premium indicator lens must never apply BackdropFilter blur',
        );

        await gesture.up();
        await tester.pumpAndSettle();
      });

      testWidgets(
          'standard quality: indicatorSettings with blur > 0 resolves to effectiveBlur == 0 on indicator',
          (tester) async {
        await tester.pumpWidget(
          createTestApp(
            child: GlassSegmentedControl(
              segments: const [
                GlassSegment(label: 'Day'),
                GlassSegment(label: 'Week'),
              ],
              selectedIndex: 0,
              onSegmentSelected: (_) {},
              quality: GlassQuality.standard,
              indicatorSettings: const LiquidGlassSettings(blur: 15),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Press down to trigger active indicator lens bloom (thickness > 0.01)
        final gesture =
            await tester.startGesture(tester.getCenter(find.text('Day')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        final indicatorGlass = tester.widget<GlassEffect>(
          find.byType(GlassEffect).first,
        );
        expect(
          indicatorGlass.settings.effectiveBlur,
          0.0,
          reason:
              'Standard indicator lens must never apply BackdropFilter blur',
        );

        await gesture.up();
        await tester.pumpAndSettle();
      });
    });

    testWidgets(
        'GlassSegmentedControl.scrollable with infinite borderRadius renders without collapsing',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: GlassSegmentedControl.scrollable(
            segments: const [
              GlassSegment(label: 'Day'),
              GlassSegment(label: 'Week'),
              GlassSegment(label: 'Month'),
            ],
            selectedIndex: 0,
            onSegmentSelected: (_) {},
            borderRadius: double.infinity,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GlassSegmentedControl), findsOneWidget);
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // Active-lens foreground contrast (inverted resting pill & activeSelectedColor)
  // ──────────────────────────────────────────────────────────────────────────

  group('GlassSegmentedControl active-lens foreground contrast', () {
    Color resolvedTextColor(WidgetTester tester, String label) {
      final textFinder = find.text(label).first;
      final textWidget = tester.widget<Text>(textFinder);
      if (textWidget.style?.color != null) {
        return textWidget.style!.color!;
      }
      final element = tester.element(textFinder);
      return DefaultTextStyle.of(element).style.color!;
    }

    testWidgets(
        'Light Mode inverted dark pill automatically transitions selected text from white to dark during press and restores at rest',
        (tester) async {
      await tester.pumpWidget(
        CupertinoApp(
          theme: const CupertinoThemeData(brightness: Brightness.light),
          home: GlassTheme(
            data: const GlassThemeData.ios27(),
            child: Center(
              child: SizedBox(
                width: 300,
                child: GlassSegmentedControl(
                  height: 56,
                  segments: const [
                    GlassSegment(
                      label: 'Day',
                      icon: Icon(CupertinoIcons.sun_max),
                    ),
                    GlassSegment(
                      label: 'Week',
                      icon: Icon(CupertinoIcons.calendar),
                    ),
                  ],
                  selectedIndex: 0,
                  onSegmentSelected: (_) {},
                  indicatorColor: const Color(0xFF121316),
                  selectedTextStyle: const TextStyle(
                    color: CupertinoColors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. At rest (thickness == 0): white text and icon on dark resting pill.
      expect(
        resolvedTextColor(tester, 'Day'),
        equals(CupertinoColors.white),
      );
      final iconElement = tester.element(find.byIcon(CupertinoIcons.sun_max));
      expect(
        IconTheme.of(iconElement).color,
        equals(CupertinoColors.white),
      );

      // 2. Press down to lift the glass lens past thickness >= 0.15.
      final gesture =
          await tester.startGesture(tester.getCenter(find.text('Day')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      final pressedColor = resolvedTextColor(tester, 'Day');
      expect(
        pressedColor.computeLuminance(),
        lessThan(0.1),
        reason:
            'Active glass lens over light background must transition selected text to dark label color',
      );
      expect(
        IconTheme.of(tester.element(find.byIcon(CupertinoIcons.sun_max)))
            .color!
            .computeLuminance(),
        lessThan(0.1),
        reason:
            'Active glass lens over light background must transition selected icon to dark label color',
      );

      // 3. Release and settle back to rest.
      await gesture.up();
      await tester.pumpAndSettle();

      expect(
        resolvedTextColor(tester, 'Day'),
        equals(CupertinoColors.white),
      );
      expect(
        IconTheme.of(tester.element(find.byIcon(CupertinoIcons.sun_max))).color,
        equals(CupertinoColors.white),
      );
    });

    testWidgets(
        'tapping a new segment keeps target label dark during transit and fades to white only as pill settles',
        (tester) async {
      var selectedIndex = 0;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => CupertinoApp(
            theme: const CupertinoThemeData(brightness: Brightness.light),
            home: GlassTheme(
              data: const GlassThemeData.ios27(),
              child: Center(
                child: SizedBox(
                  width: 300,
                  child: GlassSegmentedControl(
                    segments: const [
                      GlassSegment(label: 'Day'),
                      GlassSegment(label: 'Week'),
                    ],
                    selectedIndex: selectedIndex,
                    onSegmentSelected: (i) => setState(() => selectedIndex = i),
                    indicatorColor: const Color(0xFF121316),
                    selectedTextStyle: const TextStyle(
                      color: CupertinoColors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap 'Week' (index 1).
      await tester.tap(find.text('Week'));
      await tester.pump(); // Frame 0 after tap: pill is still at 'Day'

      expect(
        resolvedTextColor(tester, 'Week').computeLuminance(),
        lessThan(0.1),
        reason:
            'Newly tapped segment must not flash white on frame 0 while the dark pill is still at the old segment',
      );

      // Once settled at 'Week', the dark pill is opaque under 'Week' -> white text.
      await tester.pumpAndSettle();
      expect(
        resolvedTextColor(tester, 'Week'),
        equals(CupertinoColors.white),
      );
    });

    testWidgets(
        'Dark Mode inverted white pill automatically transitions selected text from dark to white during press and restores at rest',
        (tester) async {
      const darkPillText = Color(0xFF121316);
      await tester.pumpWidget(
        CupertinoApp(
          theme: const CupertinoThemeData(brightness: Brightness.dark),
          home: GlassTheme(
            data: const GlassThemeData.ios27(),
            child: Center(
              child: SizedBox(
                width: 300,
                child: GlassSegmentedControl(
                  segments: const [
                    GlassSegment(label: 'Day'),
                    GlassSegment(label: 'Week'),
                  ],
                  selectedIndex: 0,
                  onSegmentSelected: (_) {},
                  indicatorColor: CupertinoColors.white,
                  selectedTextStyle: const TextStyle(color: darkPillText),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(resolvedTextColor(tester, 'Day'), equals(darkPillText));

      final gesture =
          await tester.startGesture(tester.getCenter(find.text('Day')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      final pressedColor = resolvedTextColor(tester, 'Day');
      expect(
        pressedColor.computeLuminance(),
        greaterThan(0.9),
        reason:
            'Active glass lens over dark background must transition selected text to light label color',
      );

      await gesture.up();
      await tester.pumpAndSettle();

      expect(resolvedTextColor(tester, 'Day'), equals(darkPillText));
    });

    testWidgets(
        'explicit activeSelectedColor overrides automatic contrast in fixed and scrollable modes',
        (tester) async {
      const customLensColor = Color(0xFF007AFF);

      // Fixed mode
      await tester.pumpWidget(
        CupertinoApp(
          theme: const CupertinoThemeData(brightness: Brightness.light),
          home: GlassTheme(
            data: const GlassThemeData.ios27(),
            child: Center(
              child: SizedBox(
                width: 300,
                child: GlassSegmentedControl(
                  segments: const [
                    GlassSegment(label: 'Fixed A'),
                    GlassSegment(label: 'Fixed B'),
                  ],
                  selectedIndex: 0,
                  onSegmentSelected: (_) {},
                  indicatorColor: const Color(0xFF121316),
                  selectedTextStyle: const TextStyle(
                    color: CupertinoColors.white,
                  ),
                  activeSelectedColor: customLensColor,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        resolvedTextColor(tester, 'Fixed A'),
        equals(CupertinoColors.white),
      );

      var gesture =
          await tester.startGesture(tester.getCenter(find.text('Fixed A')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(resolvedTextColor(tester, 'Fixed A'), equals(customLensColor));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        resolvedTextColor(tester, 'Fixed A'),
        equals(CupertinoColors.white),
      );

      // Scrollable mode
      await tester.pumpWidget(
        CupertinoApp(
          theme: const CupertinoThemeData(brightness: Brightness.light),
          home: GlassTheme(
            data: const GlassThemeData.ios27(),
            child: Center(
              child: SizedBox(
                width: 300,
                child: GlassSegmentedControl.scrollable(
                  segments: const [
                    GlassSegment(label: 'Scroll A'),
                    GlassSegment(label: 'Scroll B'),
                    GlassSegment(label: 'Scroll C'),
                  ],
                  selectedIndex: 0,
                  onSegmentSelected: (_) {},
                  indicatorColor: const Color(0xFF121316),
                  selectedTextStyle: const TextStyle(
                    color: CupertinoColors.white,
                  ),
                  activeSelectedColor: customLensColor,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pumpAndSettle();

      expect(
        resolvedTextColor(tester, 'Scroll A'),
        equals(CupertinoColors.white),
      );

      gesture =
          await tester.startGesture(tester.getCenter(find.text('Scroll A')));
      await gesture.moveBy(const Offset(10, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(resolvedTextColor(tester, 'Scroll A'), equals(customLensColor));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(
        resolvedTextColor(tester, 'Scroll A'),
        equals(CupertinoColors.white),
      );
    });

    testWidgets(
        'pointer up after GlassSegmentedControl is removed does not throw',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: SizedBox(
            width: 300,
            child: GlassSegmentedControl(
              segments: [
                GlassSegment(label: 'A'),
                GlassSegment(label: 'B'),
              ],
              selectedIndex: 0,
              onSegmentSelected: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(GlassSegmentedControl)),
      );
      await tester.pump();

      await tester.pumpWidget(createTestApp(child: const SizedBox.shrink()));
      expect(find.byType(GlassSegmentedControl), findsNothing);

      await gesture.up();
      await tester.pump();

      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'pointer cancel after GlassSegmentedControl is removed does not throw',
        (tester) async {
      await tester.pumpWidget(
        createTestApp(
          child: SizedBox(
            width: 300,
            child: GlassSegmentedControl(
              segments: [
                GlassSegment(label: 'A'),
                GlassSegment(label: 'B'),
              ],
              selectedIndex: 0,
              onSegmentSelected: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(GlassSegmentedControl)),
      );
      await tester.pump();

      await tester.pumpWidget(createTestApp(child: const SizedBox.shrink()));
      expect(find.byType(GlassSegmentedControl), findsNothing);

      await gesture.cancel();
      await tester.pump();

      expect(tester.takeException(), isNull);
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // Nullable selectedIndex (no selection) & >6 segments
  // ──────────────────────────────────────────────────────────────────────────

  group('GlassSegmentedControl nullable selectedIndex', () {
    Color resolvedTextColor(WidgetTester tester, String label) {
      final textFinder = find.text(label).first;
      final textWidget = tester.widget<Text>(textFinder);
      if (textWidget.style?.color != null) {
        return textWidget.style!.color!;
      }
      final element = tester.element(textFinder);
      return DefaultTextStyle.of(element).style.color!;
    }

    Color resolvedIconColor(WidgetTester tester, IconData icon) {
      final element = tester.element(find.byIcon(icon).first);
      return IconTheme.of(element).color!;
    }

    test('accepts selectedIndex: null and >6 segments in fixed mode', () {
      final seven = List.generate(7, (i) => GlassSegment(label: 'D$i'));
      final control = GlassSegmentedControl(
        segments: seven,
        selectedIndex: null,
        onSegmentSelected: (_) {},
      );
      expect(control.selectedIndex, isNull);
      expect(control.segments, hasLength(7));

      final selectedLast = GlassSegmentedControl(
        segments: seven,
        selectedIndex: 6,
        onSegmentSelected: (_) {},
      );
      expect(selectedLast.selectedIndex, equals(6));
    });

    test('still asserts out-of-bounds non-null selectedIndex', () {
      const two = [GlassSegment(label: 'A'), GlassSegment(label: 'B')];
      expect(
        () => GlassSegmentedControl(
          segments: two,
          selectedIndex: -1,
          onSegmentSelected: (_) {},
        ),
        throwsAssertionError,
      );
      expect(
        () => GlassSegmentedControl(
          segments: two,
          selectedIndex: 2,
          onSegmentSelected: (_) {},
        ),
        throwsAssertionError,
      );
      expect(
        () => GlassSegmentedControl.scrollable(
          segments: two,
          selectedIndex: -1,
          onSegmentSelected: (_) {},
        ),
        throwsAssertionError,
      );
      expect(
        () => GlassSegmentedControl.scrollable(
          segments: two,
          selectedIndex: 2,
          onSegmentSelected: (_) {},
        ),
        throwsAssertionError,
      );
    });

    for (final nativeLens in [false, true]) {
      final mode = nativeLens ? 'native lens' : 'plain';

      testWidgets(
        'fixed ($mode): selectedIndex: null renders no indicator pill, uses unselected styles, and marks all segments unselected in semantics',
        (tester) async {
          SegmentedControlContent.debugNativeLensSupported = nativeLens;
          addTearDown(
            () => SegmentedControlContent.debugNativeLensSupported = null,
          );
          final handle = tester.ensureSemantics();
          try {
            const selectedColor = Color(0xFF00AAFF);
            const unselectedColor = Color(0xFF8899AA);
            const selectedIcon = Color(0xFFFF00AA);
            const unselectedIcon = Color(0xFF556677);

            await tester.pumpWidget(
              createTestApp(
                child: SizedBox(
                  width: 300,
                  child: GlassSegmentedControl(
                    height: 56,
                    segments: const [
                      GlassSegment(
                        label: 'First',
                        icon: Icon(CupertinoIcons.sun_max),
                      ),
                      GlassSegment(
                        label: 'Second',
                        icon: Icon(CupertinoIcons.moon),
                      ),
                      GlassSegment(
                        label: 'Third',
                        icon: Icon(CupertinoIcons.star),
                      ),
                    ],
                    selectedIndex: null,
                    onSegmentSelected: (_) {},
                    quality: nativeLens
                        ? GlassQuality.premium
                        : GlassQuality.standard,
                    selectedTextStyle: const TextStyle(color: selectedColor),
                    unselectedTextStyle:
                        const TextStyle(color: unselectedColor),
                    selectedIconColor: selectedIcon,
                    unselectedIconColor: unselectedIcon,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            expect(find.byType(AnimatedGlassIndicator), findsNothing);
            expect(find.byType(LensContentWarp), findsNothing);

            for (final label in const ['First', 'Second', 'Third']) {
              expect(resolvedTextColor(tester, label), equals(unselectedColor));
              final node = tester.getSemantics(
                find.bySemanticsLabel(label).first,
              );
              // ignore: deprecated_member_use
              expect(node.hasFlag(SemanticsFlag.isButton), isTrue);
              // ignore: deprecated_member_use
              expect(node.hasFlag(SemanticsFlag.hasSelectedState), isTrue);
              // ignore: deprecated_member_use
              expect(node.hasFlag(SemanticsFlag.isSelected), isFalse);
            }
            for (final icon in const [
              CupertinoIcons.sun_max,
              CupertinoIcons.moon,
              CupertinoIcons.star,
            ]) {
              expect(resolvedIconColor(tester, icon), equals(unselectedIcon));
            }

            // Pressing down while selectedIndex remains null must not show any
            // indicator pill or glass bloom.
            final gesture = await tester.startGesture(
              tester.getCenter(find.text('First')),
            );
            await tester.pump(const Duration(milliseconds: 100));
            expect(find.byType(AnimatedGlassIndicator), findsNothing);
            expect(find.byType(LensContentWarp), findsNothing);
            await gesture.up();
            await tester.pumpAndSettle();
          } finally {
            handle.dispose();
          }
        },
      );

      testWidgets(
        'fixed ($mode): transitions null -> 1 -> null cleanly without crash or NaN',
        (tester) async {
          SegmentedControlContent.debugNativeLensSupported = nativeLens;
          addTearDown(
            () => SegmentedControlContent.debugNativeLensSupported = null,
          );
          final handle = tester.ensureSemantics();
          try {
            int? current;
            late StateSetter setHostState;

            await tester.pumpWidget(
              createTestApp(
                child: StatefulBuilder(
                  builder: (context, setState) {
                    setHostState = setState;
                    return SizedBox(
                      width: 300,
                      child: GlassSegmentedControl(
                        segments: const [
                          GlassSegment(label: 'Zero'),
                          GlassSegment(label: 'One'),
                          GlassSegment(label: 'Two'),
                        ],
                        selectedIndex: current,
                        onSegmentSelected: (i) => setState(() => current = i),
                        quality: nativeLens
                            ? GlassQuality.premium
                            : GlassQuality.standard,
                      ),
                    );
                  },
                ),
              ),
            );
            await tester.pumpAndSettle();

            // Initial: null -> no indicator.
            expect(find.byType(AnimatedGlassIndicator), findsNothing);
            expect(find.byType(LensContentWarp), findsNothing);

            // Transition null -> 1.
            setHostState(() => current = 1);
            await tester.pumpAndSettle();
            expect(find.byType(AnimatedGlassIndicator), findsWidgets);
            if (nativeLens) {
              expect(find.byType(LensContentWarp), findsOneWidget);
            }
            final nodeOneSelected = tester.getSemantics(
              find.bySemanticsLabel('One').first,
            );
            // ignore: deprecated_member_use
            expect(nodeOneSelected.hasFlag(SemanticsFlag.isSelected), isTrue);

            // Transition 1 -> null.
            setHostState(() => current = null);
            await tester.pumpAndSettle();
            expect(find.byType(AnimatedGlassIndicator), findsNothing);
            expect(find.byType(LensContentWarp), findsNothing);
            final nodeOneUnselected = tester.getSemantics(
              find.bySemanticsLabel('One').first,
            );
            // ignore: deprecated_member_use
            expect(
                nodeOneUnselected.hasFlag(SemanticsFlag.isSelected), isFalse);
            expect(tester.takeException(), isNull);
          } finally {
            handle.dispose();
          }
        },
      );
    }

    testWidgets(
      'fixed: tapping segment 0 when selectedIndex is null calls onSegmentSelected(0)',
      (tester) async {
        int? selected;
        await tester.pumpWidget(
          createTestApp(
            child: StatefulBuilder(
              builder: (context, setState) => SizedBox(
                width: 300,
                child: GlassSegmentedControl(
                  segments: const [
                    GlassSegment(label: 'Zero'),
                    GlassSegment(label: 'One'),
                    GlassSegment(label: 'Two'),
                  ],
                  selectedIndex: selected,
                  onSegmentSelected: (i) => setState(() => selected = i),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Zero'));
        await tester.pumpAndSettle();

        expect(selected, equals(0));
        expect(find.byType(AnimatedGlassIndicator), findsWidgets);
      },
    );

    testWidgets(
      'fixed: keyboard Tab + Space and Tab + Enter on segment 0 when selectedIndex is null calls onSegmentSelected(0)',
      (tester) async {
        final activated = <int>[];
        await tester.pumpWidget(
          createTestApp(
            child: SizedBox(
              width: 300,
              child: GlassSegmentedControl(
                segments: const [
                  GlassSegment(label: 'Zero'),
                  GlassSegment(label: 'One'),
                  GlassSegment(label: 'Two'),
                ],
                selectedIndex: null,
                onSegmentSelected: activated.add,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(activated, equals([0]));

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(activated, equals([0, 0]));
      },
    );

    testWidgets(
      'fixed: dragging when selectedIndex is null calls onSegmentSelected',
      (tester) async {
        int? selected;
        await tester.pumpWidget(
          createTestApp(
            child: SizedBox(
              width: 300,
              child: GlassSegmentedControl(
                segments: const [
                  GlassSegment(label: 'Zero'),
                  GlassSegment(label: 'One'),
                  GlassSegment(label: 'Two'),
                ],
                selectedIndex: selected,
                onSegmentSelected: (i) => selected = i,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Drag from right segment across to segment 0.
        final rect = tester.getRect(find.byType(GlassSegmentedControl));
        await tester.dragFrom(
          Offset(rect.right - 20, rect.center.dy),
          Offset(-(rect.width - 40), 0),
        );
        await tester.pumpAndSettle();

        expect(selected, equals(0));
      },
    );

    for (final nativeLens in [false, true]) {
      final mode = nativeLens ? 'native lens' : 'plain';

      testWidgets(
        'scrollable ($mode): selectedIndex: null renders no pill, taps segment 0, and transitions null -> 1 -> null',
        (tester) async {
          SegmentedControlContent.debugNativeLensSupported = nativeLens;
          addTearDown(
            () => SegmentedControlContent.debugNativeLensSupported = null,
          );
          final scrollController = ScrollController();
          addTearDown(scrollController.dispose);
          final handle = tester.ensureSemantics();
          try {
            const selectedColor = Color(0xFF00AAFF);
            const unselectedColor = Color(0xFF8899AA);
            int? current;
            final calls = <int>[];
            late StateSetter setHostState;

            await tester.pumpWidget(
              createTestApp(
                child: StatefulBuilder(
                  builder: (context, setState) {
                    setHostState = setState;
                    return SizedBox(
                      width: 240,
                      child: GlassSegmentedControl.scrollable(
                        scrollController: scrollController,
                        segments: const [
                          GlassSegment(label: 'Zero'),
                          GlassSegment(label: 'One'),
                          GlassSegment(label: 'Two'),
                          GlassSegment(label: 'Three'),
                        ],
                        selectedIndex: current,
                        onSegmentSelected: (i) {
                          calls.add(i);
                          setState(() => current = i);
                        },
                        quality: nativeLens
                            ? GlassQuality.premium
                            : GlassQuality.standard,
                        selectedTextStyle:
                            const TextStyle(color: selectedColor),
                        unselectedTextStyle:
                            const TextStyle(color: unselectedColor),
                      ),
                    );
                  },
                ),
              ),
            );
            await tester.pumpAndSettle();

            // Initial null state: no pill, unselected styling & semantics.
            expect(find.byType(AnimatedGlassIndicator), findsNothing);
            expect(find.byType(LensContentWarp), findsNothing);
            expect(resolvedTextColor(tester, 'Zero'), equals(unselectedColor));
            for (final label in const ['Zero', 'One', 'Two', 'Three']) {
              final node = tester.getSemantics(
                find.bySemanticsLabel(label).first,
              );
              // ignore: deprecated_member_use
              expect(node.hasFlag(SemanticsFlag.isSelected), isFalse);
            }

            // Tap segment 0 -> calls onSegmentSelected(0) and shows pill.
            await tester.tap(find.text('Zero').first);
            await tester.pumpAndSettle();
            expect(calls, equals([0]));
            expect(current, equals(0));
            expect(find.byType(AnimatedGlassIndicator), findsWidgets);

            // Reset to null -> pill hides again.
            setHostState(() => current = null);
            await tester.pumpAndSettle();
            expect(find.byType(AnimatedGlassIndicator), findsNothing);
            expect(find.byType(LensContentWarp), findsNothing);

            // Transition null -> 1 -> null cleanly.
            setHostState(() => current = 1);
            await tester.pumpAndSettle();
            expect(find.byType(AnimatedGlassIndicator), findsWidgets);
            if (nativeLens) {
              expect(find.byType(LensContentWarp), findsOneWidget);
            }

            setHostState(() => current = null);
            await tester.pumpAndSettle();
            expect(find.byType(AnimatedGlassIndicator), findsNothing);
            expect(find.byType(LensContentWarp), findsNothing);
            expect(tester.takeException(), isNull);
          } finally {
            handle.dispose();
          }
        },
      );
    }

    testWidgets(
      'scrollable: dynamic segment list change while selectedIndex is null does not crash',
      (tester) async {
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);
        var segments = const [
          GlassSegment(label: 'A'),
          GlassSegment(label: 'B'),
          GlassSegment(label: 'C'),
        ];
        late StateSetter setHostState;

        await tester.pumpWidget(
          createTestApp(
            child: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return SizedBox(
                  width: 240,
                  child: GlassSegmentedControl.scrollable(
                    scrollController: scrollController,
                    regridDuration: const Duration(milliseconds: 180),
                    segments: segments,
                    selectedIndex: null,
                    onSegmentSelected: (_) {},
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        setHostState(() {
          segments = const [
            GlassSegment(label: 'A'),
            GlassSegment(label: 'B'),
            GlassSegment(label: 'C'),
            GlassSegment(label: 'D'),
            GlassSegment(label: 'E'),
          ];
        });
        await tester.pumpAndSettle();

        expect(find.byType(AnimatedGlassIndicator), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('GlassSegmentedControl drag, disabled, RTL flick, and remeasure fixes',
      () {
    testWidgets(
      'scrollable: shrinking tabs mid-drag does not throw RangeError and '
      'drag-cancel snaps indicator back to selectedIndex',
      (tester) async {
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);
        var segments = const [
          GlassSegment(label: 'One'),
          GlassSegment(label: 'Two'),
          GlassSegment(label: 'Three'),
          GlassSegment(label: 'Four'),
        ];
        var selected = 0;
        late StateSetter setHostState;

        await tester.pumpWidget(
          createTestApp(
            child: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return SizedBox(
                  width: 320,
                  child: GlassSegmentedControl.scrollable(
                    scrollController: scrollController,
                    regridDuration: Duration.zero,
                    segments: segments,
                    selectedIndex: selected,
                    onSegmentSelected: (i) => setState(() => selected = i),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Start dragging indicator, then cancel: indicator snaps back to tab 0.
        final tab0RectBefore = tester.getRect(find.text('One').first);
        final cancelGesture = await tester.startGesture(tab0RectBefore.center);
        await cancelGesture.moveBy(const Offset(40, 0));
        await tester.pump();
        await cancelGesture.cancel();
        await tester.pumpAndSettle();
        expect(selected, 0);

        final indicatorAfterCancel = tester.widget<AnimatedGlassIndicator>(
          find.byType(AnimatedGlassIndicator).first,
        );
        expect(
          indicatorAfterCancel.exactOffset,
          closeTo(0.0, 1.0),
          reason: 'Drag cancel must snap scrollable indicator back to tab 0.',
        );

        // 2. Start dragging indicator, shrink tabs mid-drag, then lift finger.
        final shrinkGesture = await tester.startGesture(tab0RectBefore.center);
        await shrinkGesture.moveBy(const Offset(90, 0));
        await tester.pump();

        setHostState(() {
          segments = const [
            GlassSegment(label: 'One'),
            GlassSegment(label: 'Two'),
          ];
        });
        await tester.pump();

        await shrinkGesture.up();
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'fixed: dragging or drag-cancelling onto a disabled segment does not '
      'invoke onSegmentSelected and snaps indicator back',
      (tester) async {
        final calls = <int>[];

        await tester.pumpWidget(
          createTestApp(
            child: SizedBox(
              width: 300,
              child: GlassSegmentedControl(
                segments: const [
                  GlassSegment(label: 'A'),
                  GlassSegment(label: 'Disabled', enabled: false),
                  GlassSegment(label: 'C'),
                ],
                selectedIndex: 0,
                onSegmentSelected: calls.add,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final aCenter = tester.getCenter(find.text('A').first);
        final disabledCenter = tester.getCenter(find.text('Disabled').first);

        // Drag onto disabled segment and release.
        final drag = await tester.startGesture(aCenter);
        await drag.moveTo(disabledCenter);
        await tester.pump();
        await drag.up();
        await tester.pumpAndSettle();

        expect(calls, isEmpty);
        expect(
          tester
              .widget<AnimatedGlassIndicator>(
                find.byType(AnimatedGlassIndicator).first,
              )
              .alignment
              .resolve(TextDirection.ltr)
              .x,
          closeTo(-1.0, 0.05),
        );

        // Drag onto disabled segment and cancel.
        final cancelDrag = await tester.startGesture(aCenter);
        await cancelDrag.moveTo(disabledCenter);
        await tester.pump();
        await cancelDrag.cancel();
        await tester.pumpAndSettle();

        expect(calls, isEmpty);
        expect(
          tester
              .widget<AnimatedGlassIndicator>(
                find.byType(AnimatedGlassIndicator).first,
              )
              .alignment
              .resolve(TextDirection.ltr)
              .x,
          closeTo(-1.0, 0.05),
        );
      },
    );

    testWidgets(
      'scrollable: dragging onto a disabled segment does not invoke '
      'onSegmentSelected and snaps indicator back',
      (tester) async {
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);
        final calls = <int>[];

        await tester.pumpWidget(
          createTestApp(
            child: SizedBox(
              width: 320,
              child: GlassSegmentedControl.scrollable(
                scrollController: scrollController,
                segments: const [
                  GlassSegment(label: 'Alpha'),
                  GlassSegment(label: 'Locked', enabled: false),
                  GlassSegment(label: 'Gamma'),
                ],
                selectedIndex: 0,
                onSegmentSelected: calls.add,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final alphaCenter = tester.getCenter(find.text('Alpha').first);
        final lockedCenter = tester.getCenter(find.text('Locked').first);

        final drag = await tester.startGesture(alphaCenter);
        await drag.moveTo(lockedCenter);
        await tester.pump();
        await drag.up();
        await tester.pumpAndSettle();

        expect(calls, isEmpty);
        expect(
          tester
              .widget<AnimatedGlassIndicator>(
                find.byType(AnimatedGlassIndicator).first,
              )
              .exactOffset,
          closeTo(0.0, 1.0),
        );
      },
    );

    for (final nativeLens in [false, true]) {
      final mode = nativeLens ? 'native lens' : 'plain';
      testWidgets(
        'fixed ($mode): disabled segment exposes no SemanticsAction.tap',
        (tester) async {
          SegmentedControlContent.debugNativeLensSupported = nativeLens;
          addTearDown(
            () => SegmentedControlContent.debugNativeLensSupported = null,
          );
          final handle = tester.ensureSemantics();
          try {
            await tester.pumpWidget(
              createTestApp(
                child: SizedBox(
                  width: 300,
                  child: GlassSegmentedControl(
                    segments: const [
                      GlassSegment(label: 'Active'),
                      GlassSegment(label: 'Blocked', enabled: false),
                    ],
                    selectedIndex: 0,
                    onSegmentSelected: (_) {},
                    quality: nativeLens
                        ? GlassQuality.premium
                        : GlassQuality.standard,
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            final activeData = tester
                .getSemantics(find.bySemanticsLabel('Active').first)
                .getSemanticsData();
            final blockedData = tester
                .getSemantics(find.bySemanticsLabel('Blocked').first)
                .getSemanticsData();

            expect(activeData.hasAction(SemanticsAction.tap), isTrue);
            expect(blockedData.hasAction(SemanticsAction.tap), isFalse);
          } finally {
            handle.dispose();
          }
        },
      );
    }

    testWidgets(
      'fixed RTL: flicking physically left from segment 0 projects forward to '
      'segment 1',
      (tester) async {
        var selected = 0;

        await tester.pumpWidget(
          createTestApp(
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: StatefulBuilder(
                builder: (context, setState) => SizedBox(
                  width: 300,
                  child: GlassSegmentedControl(
                    segments: const [
                      GlassSegment(label: 'First'),
                      GlassSegment(label: 'Second'),
                      GlassSegment(label: 'Third'),
                    ],
                    selectedIndex: selected,
                    onSegmentSelected: (i) => setState(() => selected = i),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // In RTL, segment 0 ('First') is on the physical right. A short
        // high-velocity fling physically left (-dx) should project forward to
        // segment 1 ('Second').
        await tester.fling(
          find.text('First').first,
          const Offset(-40, 0),
          1200,
        );
        await tester.pumpAndSettle();

        expect(selected, equals(1));
      },
    );

    testWidgets(
      'scrollable: changing segment label at constant length remeasures tab '
      'widths and updates indicator width',
      (tester) async {
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);
        var firstLabel = 'A';
        late StateSetter setHostState;

        await tester.pumpWidget(
          createTestApp(
            child: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return SizedBox(
                  width: 360,
                  child: GlassSegmentedControl.scrollable(
                    scrollController: scrollController,
                    segments: [
                      GlassSegment(label: firstLabel),
                      const GlassSegment(label: 'B'),
                    ],
                    selectedIndex: 0,
                    onSegmentSelected: (_) {},
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        final initialIndicatorWidth = tester
            .widget<AnimatedGlassIndicator>(
              find.byType(AnimatedGlassIndicator).first,
            )
            .exactWidth!;

        setHostState(() => firstLabel = 'Much Longer Segment Label');
        await tester.pumpAndSettle();

        final updatedIndicatorWidth = tester
            .widget<AnimatedGlassIndicator>(
              find.byType(AnimatedGlassIndicator).first,
            )
            .exactWidth!;
        expect(
          updatedIndicatorWidth,
          greaterThan(initialIndicatorWidth + 40),
          reason: 'Indicator width must remeasure when segment label grows at '
              'constant tabs.length.',
        );
      },
    );
  });
}

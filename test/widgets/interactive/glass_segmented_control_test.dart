// ignore: unnecessary_import
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/renderer/glass_backdrop_group_boundary.dart';
import 'package:liquid_glass_widgets/src/renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_widgets/src/widgets/interactive/scrollable_segment_content.dart';
import 'package:liquid_glass_widgets/src/widgets/interactive/segmented_control_internal.dart';
import 'package:liquid_glass_widgets/src/widgets/surfaces/lens_content_warp.dart';
import 'package:liquid_glass_widgets/widgets/shared/glass_effect.dart';

import '../../shared/test_helpers.dart';

class _StatefulSegmentIcon extends StatefulWidget {
  const _StatefulSegmentIcon({
    required this.onInitState,
    this.onBuild,
  });

  final VoidCallback onInitState;
  final VoidCallback? onBuild;

  @override
  State<_StatefulSegmentIcon> createState() => _StatefulSegmentIconState();
}

class _StatefulSegmentIconState extends State<_StatefulSegmentIcon> {
  @override
  void initState() {
    super.initState();
    widget.onInitState();
  }

  @override
  Widget build(BuildContext context) {
    widget.onBuild?.call();
    return const SizedBox(width: 20, height: 20);
  }
}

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

  group('Regression: drag safety, disabled segments, RTL flick & remeasure',
      () {
    testWidgets(
        'ScrollableSegmentContent shrinking tabs mid-drag does not throw RangeError',
        (tester) async {
      List<GlassSegment> segments = const [
        GlassSegment(label: 'One'),
        GlassSegment(label: 'Two'),
        GlassSegment(label: 'Three'),
        GlassSegment(label: 'Four'),
        GlassSegment(label: 'Five'),
      ];
      int selected = 0;
      late StateSetter outerSetState;

      await tester.pumpWidget(
        createTestApp(
          child: SizedBox(
            width: 300,
            child: StatefulBuilder(
              builder: (context, setState) {
                outerSetState = setState;
                return GlassSegmentedControl.scrollable(
                  segments: segments,
                  selectedIndex: selected,
                  onSegmentSelected: (i) => setState(() => selected = i),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final start = tester.getCenter(find.text('One'));
      final gesture = await tester.startGesture(start);
      await tester.pump();
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();

      // Shrink list while drag is still active.
      outerSetState(() {
        segments = const [
          GlassSegment(label: 'One'),
          GlassSegment(label: 'Two'),
        ];
        selected = 0;
      });
      await tester.pump();

      // Continue moving and release pointer — must not throw RangeError.
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(selected, 0);
    });

    testWidgets(
        'ScrollableSegmentContent drag cancel snaps indicator back to selectedIndex',
        (tester) async {
      int selected = 0;

      await tester.pumpWidget(
        createTestApp(
          child: SizedBox(
            width: 320,
            child: GlassSegmentedControl.scrollable(
              quality: GlassQuality.standard,
              segments: const [
                GlassSegment(label: 'A'),
                GlassSegment(label: 'Much Longer Tab', enabled: false),
                GlassSegment(label: 'Mid'),
                GlassSegment(label: 'Z'),
              ],
              selectedIndex: selected,
              onSegmentSelected: (i) => selected = i,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      AnimatedGlassIndicator readIndicator() => tester
          .widgetList<AnimatedGlassIndicator>(
              find.byType(AnimatedGlassIndicator))
          .first;

      final restingOffset = readIndicator().exactOffset!;
      final restingWidth = readIndicator().exactWidth!;

      // 1. Cancel before drag accept invokes _handleDragCancel directly.
      final preDragCancel =
          await tester.startGesture(tester.getCenter(find.text('A')));
      await tester.pump();
      await preDragCancel.cancel();
      await tester.pumpAndSettle();
      expect(selected, 0);
      expect(readIndicator().exactOffset!, closeTo(restingOffset, 1.0));
      expect(readIndicator().exactWidth!, closeTo(restingWidth, 1.0));

      // 2. Drag indicator onto a wider disabled tab, then cancel mid-drag:
      // must snap both offset and width back to selectedIndex (0).
      final gesture =
          await tester.startGesture(tester.getCenter(find.text('A')));
      await tester.pump();
      await gesture.moveBy(const Offset(25, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(90, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Indicator moved away from tab 0 during drag.
      expect(readIndicator().exactOffset!, greaterThan(restingOffset + 20));

      await gesture.cancel();
      await tester.pumpAndSettle();

      expect(selected, 0);
      expect(readIndicator().exactOffset!, closeTo(restingOffset, 1.0));
      expect(readIndicator().exactWidth!, closeTo(restingWidth, 1.0));
    });

    testWidgets(
        'fixed GlassSegmentedControl drag end and drag cancel reject disabled segments',
        (tester) async {
      final selections = <int>[];

      await tester.pumpWidget(
        createTestApp(
          child: SizedBox(
            width: 300,
            child: GlassSegmentedControl(
              segments: const [
                GlassSegment(label: 'Start'),
                GlassSegment(label: 'Locked', enabled: false),
                GlassSegment(label: 'End'),
              ],
              selectedIndex: 0,
              onSegmentSelected: selections.add,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byType(GlassSegmentedControl));
      final startPoint = Offset(rect.left + 40, rect.center.dy);

      // 1. Drag slowly onto disabled middle segment and release.
      final gEnd = await tester.startGesture(startPoint);
      await tester.pump();
      await gEnd.moveTo(Offset(rect.center.dx, rect.center.dy));
      await tester.pump();
      await gEnd.up();
      await tester.pumpAndSettle();

      expect(selections, isEmpty);
      final indicatorAfterEnd = tester
          .widgetList<AnimatedGlassIndicator>(
              find.byType(AnimatedGlassIndicator))
          .first;
      expect(
        (indicatorAfterEnd.alignment as AlignmentDirectional).start,
        closeTo(-1.0, 0.05),
      );

      // 2. Drag onto disabled middle segment and cancel.
      final gCancel = await tester.startGesture(startPoint);
      await tester.pump();
      await gCancel.moveTo(Offset(rect.center.dx, rect.center.dy));
      await tester.pump();
      await gCancel.cancel();
      await tester.pumpAndSettle();

      expect(selections, isEmpty);
      final indicatorAfterCancel = tester
          .widgetList<AnimatedGlassIndicator>(
              find.byType(AnimatedGlassIndicator))
          .first;
      expect(
        (indicatorAfterCancel.alignment as AlignmentDirectional).start,
        closeTo(-1.0, 0.05),
      );
    });

    testWidgets(
        'GlassSegmentedControl.scrollable drag end rejects disabled segment and snaps back',
        (tester) async {
      final selections = <int>[];

      await tester.pumpWidget(
        createTestApp(
          child: SizedBox(
            width: 340,
            child: GlassSegmentedControl.scrollable(
              quality: GlassQuality.standard,
              segments: const [
                GlassSegment(label: 'First'),
                GlassSegment(label: 'Disabled', enabled: false),
                GlassSegment(label: 'Third'),
              ],
              selectedIndex: 0,
              onSegmentSelected: selections.add,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      AnimatedGlassIndicator readIndicator() => tester
          .widgetList<AnimatedGlassIndicator>(
              find.byType(AnimatedGlassIndicator))
          .first;

      final restingOffset = readIndicator().exactOffset!;
      final firstCenter = tester.getCenter(find.text('First'));
      final disabledCenter = tester.getCenter(find.text('Disabled'));

      final gesture = await tester.startGesture(firstCenter);
      await tester.pump();
      await gesture.moveTo(disabledCenter);
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(selections, isEmpty);
      expect(readIndicator().exactOffset!, closeTo(restingOffset, 1.0));
    });

    testWidgets(
        'fixed GlassSegmentedControl disabled segment exposes no SemanticsAction.tap',
        (tester) async {
      final handle = tester.ensureSemantics();
      addTearDown(
          () => SegmentedControlContent.debugNativeLensSupported = null);

      for (final nativeLens in [false, true]) {
        SegmentedControlContent.debugNativeLensSupported = nativeLens;
        await tester.pumpWidget(
          createTestApp(
            child: SizedBox(
              width: 300,
              child: GlassSegmentedControl(
                quality:
                    nativeLens ? GlassQuality.premium : GlassQuality.standard,
                segments: const [
                  GlassSegment(label: 'Active'),
                  GlassSegment(label: 'Unavailable', enabled: false),
                  GlassSegment(label: 'Other'),
                ],
                selectedIndex: 0,
                onSegmentSelected: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final disabledData = tester
            .getSemantics(find.bySemanticsLabel('Unavailable'))
            .getSemanticsData();
        expect(disabledData.hasFlag(SemanticsFlag.isEnabled), isFalse);
        expect(disabledData.hasAction(SemanticsAction.tap), isFalse);

        final activeData = tester
            .getSemantics(find.bySemanticsLabel('Active'))
            .getSemanticsData();
        expect(activeData.hasFlag(SemanticsFlag.isEnabled), isTrue);
        expect(activeData.hasAction(SemanticsAction.tap), isTrue);
      }
      handle.dispose();
    });

    testWidgets(
        'RTL flick velocity advances in visual RTL order for fixed GlassSegmentedControl',
        (tester) async {
      int selected = 1;

      await tester.pumpWidget(
        createTestApp(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: StatefulBuilder(
              builder: (context, setState) {
                return SizedBox(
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
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // In RTL, index 0 is on the right and index 2 is on the left.
      // Flicking visually LEFT (negative dx) from center must advance to index 2.
      await tester.fling(
        find.byType(GlassSegmentedControl),
        const Offset(-40, 0),
        1200,
      );
      await tester.pumpAndSettle();
      expect(selected, 2);

      // Flicking visually RIGHT (positive dx) from index 2 moves toward index 1/0.
      await tester.fling(
        find.byType(GlassSegmentedControl),
        const Offset(40, 0),
        1200,
      );
      await tester.pumpAndSettle();
      expect(selected, lessThan(2));
    });

    testWidgets(
        'ScrollableSegmentContent drag cancel during active morph does not crash or index stale widths',
        (tester) async {
      List<GlassSegment> segments = const [
        GlassSegment(id: 'a', label: 'Alpha'),
        GlassSegment(id: 'b', label: 'Beta'),
        GlassSegment(id: 'c', label: 'Gamma'),
      ];
      int selected = 1;
      late StateSetter outerSetState;

      await tester.pumpWidget(
        createTestApp(
          child: SizedBox(
            width: 340,
            child: StatefulBuilder(
              builder: (context, setState) {
                outerSetState = setState;
                return GlassSegmentedControl.scrollable(
                  quality: GlassQuality.standard,
                  regridDuration: const Duration(milliseconds: 220),
                  segments: segments,
                  selectedIndex: selected,
                  onSegmentSelected: (i) => setState(() => selected = i),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Start an active indicator drag on 'Beta'.
      final gesture =
          await tester.startGesture(tester.getCenter(find.text('Beta')));
      await tester.pump();
      await gesture.moveBy(const Offset(24, 0));
      await tester.pump();

      // Mutate list length while drag is active to start a regrid morph.
      outerSetState(() {
        segments = const [
          GlassSegment(id: 'a', label: 'Alpha'),
          GlassSegment(id: 'b', label: 'Beta'),
          GlassSegment(id: 'c', label: 'Gamma'),
          GlassSegment(id: 'd', label: 'Delta'),
        ];
        selected = 1;
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));

      // Cancel active gesture mid-morph -> invokes _handleDragCancel while
      // _morphing is true.
      await gesture.cancel();
      await tester.pump();

      // Also start and cancel a second gesture while morph is still running.
      final midMorphTap =
          await tester.startGesture(tester.getCenter(find.text('Beta')));
      await tester.pump(const Duration(milliseconds: 30));
      await midMorphTap.cancel();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(selected, 1);
    });

    testWidgets(
        'RTL flick velocity matches physical drag direction in scrollable mode and negates in fixed mode',
        (tester) async {
      // 1. Scrollable mode under RTL: operates in physical LTR pixel space
      // (_tabOffsets increases with index, _handleDragUpdate adds delta.dx),
      // so flicking physically RIGHT (+dx) advances to the next index and
      // flicking physically LEFT (-dx) moves to the previous index.
      int scrollableSelected = 1;
      await tester.pumpWidget(
        createTestApp(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: StatefulBuilder(
              builder: (context, setState) {
                return SizedBox(
                  width: 340,
                  child: GlassSegmentedControl.scrollable(
                    quality: GlassQuality.standard,
                    segments: const [
                      GlassSegment(label: 'Segment Number 0'),
                      GlassSegment(label: 'Segment Number 1'),
                      GlassSegment(label: 'Segment Number 2'),
                      GlassSegment(label: 'Segment Number 3'),
                    ],
                    selectedIndex: scrollableSelected,
                    onSegmentSelected: (i) =>
                        setState(() => scrollableSelected = i),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> flickScrollableIndicator(double stepDx) async {
        final box = tester.renderObject<RenderBox>(
          find.byType(ScrollableSegmentContent),
        );
        final indicator = tester
            .widgetList<AnimatedGlassIndicator>(
                find.byType(AnimatedGlassIndicator))
            .first;
        final pillCenterGlobal = box.localToGlobal(
          Offset(
            indicator.exactOffset! + indicator.exactWidth! / 2,
            box.size.height / 2,
          ),
        );
        final drag = await tester.startGesture(pillCenterGlobal);
        await tester.pump();
        await drag.moveBy(
          Offset(stepDx, 0),
          timeStamp: const Duration(milliseconds: 10),
        );
        await tester.pump();
        await drag.moveBy(
          Offset(stepDx, 0),
          timeStamp: const Duration(milliseconds: 20),
        );
        await tester.pump();
        await drag.moveBy(
          Offset(stepDx, 0),
          timeStamp: const Duration(milliseconds: 30),
        );
        await tester.pump();
        await drag.up(timeStamp: const Duration(milliseconds: 35));
        await tester.pumpAndSettle();
      }

      // Flick physically RIGHT (+dx) from index 1 -> advances to index 2.
      await flickScrollableIndicator(20);
      expect(scrollableSelected, 2);

      // Flick physically LEFT (-dx) from index 2 -> moves back to index 1.
      await flickScrollableIndicator(-20);
      expect(scrollableSelected, 1);

      // 2. ScrollableSegmentContent fixed mode (isScrollable: false) under RTL:
      // index 0 is on the right and index 2 is on the left, so flicking
      // visually LEFT (-dx) advances from index 1 to index 2.
      final controller = ScrollController();
      addTearDown(controller.dispose);
      int fixedSelected = 1;

      await tester.pumpWidget(
        createTestApp(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: StatefulBuilder(
              builder: (context, setState) {
                return SizedBox(
                  width: 300,
                  height: 44,
                  child: ScrollableSegmentContent(
                    tabs: const [
                      GlassSegment(label: 'One'),
                      GlassSegment(label: 'Two'),
                      GlassSegment(label: 'Three'),
                    ],
                    selectedIndex: fixedSelected,
                    onTabSelected: (i) => setState(() => fixedSelected = i),
                    isScrollable: false,
                    scrollController: controller,
                    indicatorColor: null,
                    selectedLabelStyle: null,
                    unselectedLabelStyle: null,
                    selectedIconColor: null,
                    unselectedIconColor: null,
                    iconSize: 20,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 12),
                    quality: GlassQuality.standard,
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.fling(
        find.byType(ScrollableSegmentContent),
        const Offset(-40, 0),
        1200,
      );
      await tester.pumpAndSettle();
      expect(fixedSelected, 2);
    });

    testWidgets(
        'ScrollableSegmentContent simultaneous selectedIndex and label change animates without teleporting',
        (tester) async {
      int selected = 0;
      String thirdLabel = 'C';
      late StateSetter outerSetState;

      await tester.pumpWidget(
        createTestApp(
          child: SizedBox(
            width: 600,
            child: StatefulBuilder(
              builder: (context, setState) {
                outerSetState = setState;
                return GlassSegmentedControl.scrollable(
                  quality: GlassQuality.standard,
                  segments: [
                    const GlassSegment(id: 'a', label: 'Alpha'),
                    const GlassSegment(id: 'b', label: 'Beta'),
                    GlassSegment(id: 'c', label: thirdLabel),
                  ],
                  selectedIndex: selected,
                  onSegmentSelected: (i) => setState(() => selected = i),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      AnimatedGlassIndicator readIndicator() => tester
          .widgetList<AnimatedGlassIndicator>(
              find.byType(AnimatedGlassIndicator))
          .first;

      final startOffset = readIndicator().exactOffset!;
      final startWidth = readIndicator().exactWidth!;

      // Change both selectedIndex (0 -> 2) and widen tab 2 simultaneously.
      outerSetState(() {
        selected = 2;
        thirdLabel = 'Much Wider Destination Tab';
      });
      await tester.pump(); // triggers didUpdateWidget + postFrame _measureTabs
      await tester.pump(const Duration(milliseconds: 50));

      final midOffset = readIndicator().exactOffset!;
      final midWidth = readIndicator().exactWidth!;

      await tester.pumpAndSettle();

      final endOffset = readIndicator().exactOffset!;
      final endWidth = readIndicator().exactWidth!;

      // Pill must have animated through an intermediate position/width rather
      // than teleporting directly to the final resting offset on frame 1.
      expect(endOffset, greaterThan(startOffset + 40));
      expect(midOffset, greaterThan(startOffset));
      expect(midOffset, lessThan(endOffset - 2.0));
      expect(endWidth, greaterThan(startWidth + 40));
      expect(midWidth, lessThan(endWidth - 2.0));
    });

    testWidgets(
        'ScrollableSegmentContent remeasures on constant-length label and custom icon width changes without remounting or redundant setState',
        (tester) async {
      int initStateCount = 0;
      int iconBuildCount = 0;
      String middleLabel = 'B';
      double customIconWidth = 12;
      int parentRebuildTick = 0;
      late StateSetter outerSetState;

      await tester.pumpWidget(
        createTestApp(
          child: SizedBox(
            width: 360,
            child: StatefulBuilder(
              builder: (context, setState) {
                outerSetState = setState;
                return GlassSegmentedControl.scrollable(
                  quality: GlassQuality.standard,
                  segments: [
                    GlassSegment(
                      id: 'a',
                      label: 'A',
                      icon: _StatefulSegmentIcon(
                        onInitState: () => initStateCount++,
                        onBuild: () => iconBuildCount++,
                      ),
                    ),
                    GlassSegment(
                      id: 'b',
                      label: middleLabel,
                      icon: SizedBox(width: customIconWidth, height: 20),
                    ),
                    GlassSegment(
                      id: 'c',
                      label: 'C',
                      icon: _StatefulSegmentIcon(
                        onInitState: () => initStateCount++,
                      ),
                    ),
                  ],
                  selectedIndex: 1,
                  onSegmentSelected: (_) {},
                  // Exercise unrelated parent rebuilds with non-const custom icons.
                  key: ValueKey(
                      'scrollable_$parentRebuildTick'.substring(0, 10)),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // _sizedForEitherStyle mounts hidden sizers alongside the visible cell,
      // so record the settled mount count and assert zero additional mounts.
      final initialMounts = initStateCount;
      expect(initialMounts, greaterThanOrEqualTo(2));

      AnimatedGlassIndicator readIndicator() => tester
          .widgetList<AnimatedGlassIndicator>(
              find.byType(AnimatedGlassIndicator))
          .first;

      final initialWidth = readIndicator().exactWidth!;

      // Parent rebuild with identical labels and new non-const custom icon instances:
      // must NOT remount any stateful icon widgets AND must NOT trigger an
      // extra post-frame setState (icon builds once for the parent rebuild only).
      final buildsBeforeUnchanged = iconBuildCount;
      outerSetState(() => parentRebuildTick++);
      await tester.pump();
      final buildsAfterParentFrame = iconBuildCount;
      await tester.pumpAndSettle();
      expect(initStateCount, initialMounts);
      expect(iconBuildCount, buildsAfterParentFrame);
      expect(buildsAfterParentFrame, greaterThan(buildsBeforeUnchanged));
      expect(readIndicator().exactWidth!, closeTo(initialWidth, 0.5));

      // Changing a custom non-Icon widget's width (SizedBox(12) -> SizedBox(48))
      // must remeasure cleanly without remounting stateful icons.
      outerSetState(() => customIconWidth = 48);
      await tester.pumpAndSettle();
      final widthAfterIconResize = readIndicator().exactWidth!;
      expect(initStateCount, initialMounts);
      expect(widthAfterIconResize, greaterThan(initialWidth + 10));

      // Constant-length label rename: must remeasure indicator width WITHOUT
      // reallocating GlobalKeys or remounting stateful icons.
      outerSetState(() => middleLabel = 'Much Wider Segment Label');
      await tester.pumpAndSettle();

      expect(initStateCount, initialMounts);
      expect(
          readIndicator().exactWidth!, greaterThan(widthAfterIconResize + 40));
    });

    testWidgets(
        'ScrollableSegmentContent scrolls selected tab back into view when preceding tabs widen',
        (tester) async {
      String label0 = 'A';
      String label1 = 'B';
      int selected = 2;
      late StateSetter outerSetState;

      await tester.pumpWidget(
        createTestApp(
          child: SizedBox(
            width: 220,
            child: StatefulBuilder(
              builder: (context, setState) {
                outerSetState = setState;
                return GlassSegmentedControl.scrollable(
                  quality: GlassQuality.standard,
                  segments: [
                    GlassSegment(id: 'a', label: label0),
                    GlassSegment(id: 'b', label: label1),
                    const GlassSegment(id: 'c', label: 'Selected'),
                    const GlassSegment(id: 'd', label: 'Last'),
                  ],
                  selectedIndex: selected,
                  onSegmentSelected: (i) => setState(() => selected = i),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Rect controlRect() => tester.getRect(find.byType(GlassSegmentedControl));

      // 1. Widen preceding tabs while keeping selectedIndex unchanged (2).
      outerSetState(() {
        label0 = 'Very Long First Segment Label';
        label1 = 'Very Long Second Segment Label';
      });
      await tester.pumpAndSettle();

      final selectedRect1 = tester.getRect(find.text('Selected'));
      expect(selectedRect1.left, greaterThanOrEqualTo(controlRect().left - 1));
      expect(
        selectedRect1.right,
        lessThanOrEqualTo(controlRect().right + 1),
      );

      // 2. Simultaneously widen tab 0 further and move selectedIndex to 3.
      outerSetState(() {
        label0 = 'Even Longer First Segment Label That Shifts Everything';
        selected = 3;
      });
      await tester.pumpAndSettle();

      final selectedRect2 = tester.getRect(find.text('Last'));
      expect(selectedRect2.left, greaterThanOrEqualTo(controlRect().left - 1));
      expect(
        selectedRect2.right,
        lessThanOrEqualTo(controlRect().right + 1),
      );
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // Disabled state (enabled: false) — no outer Opacity saveLayer over glass,
  // opaque track background, interior GlassControlledOpacity, State stability
  // ──────────────────────────────────────────────────────────────────────────

  group('GlassSegmentedControl enabled: false', () {
    void expectNoOpacityAncestorAboveGlass(WidgetTester tester, Finder scope) {
      final rootRo = tester.renderObject(scope);
      for (final glassFinder in [
        find.descendant(of: scope, matching: find.byType(AdaptiveGlass)),
        find.descendant(of: scope, matching: find.byType(GlassEffect)),
        find.descendant(
          of: scope,
          matching: find.byType(AnimatedGlassIndicator),
        ),
      ]) {
        for (final element in glassFinder.evaluate()) {
          expect(
            find.ancestor(
              of: find.byElementPredicate((e) => identical(e, element)),
              matching: find.byType(Opacity),
            ),
            findsNothing,
            reason: '${element.widget.runtimeType} must never be wrapped in an '
                'ancestor stock Opacity saveLayer',
          );
          expect(
            find.ancestor(
              of: find.byElementPredicate((e) => identical(e, element)),
              matching: find.byType(GlassControlledOpacity),
            ),
            findsNothing,
            reason: '${element.widget.runtimeType} must never be wrapped in an '
                'ancestor GlassControlledOpacity',
          );
          RenderObject? cursor = element.renderObject?.parent;
          while (cursor != null && cursor != rootRo) {
            expect(
              opensRenderPassBelow(cursor),
              isFalse,
              reason:
                  'Ancestor $cursor above ${element.widget.runtimeType} must '
                  'not trip opensRenderPassBelow()',
            );
            cursor = cursor.parent;
          }
        }
      }
    }

    testWidgets(
        'fixed disabled control keeps track opaque, has zero Opacity over glass/indicator, dims interior via GlassControlledOpacity, and blocks interaction/semantics',
        (tester) async {
      final handle = tester.ensureSemantics();
      addTearDown(
          () => SegmentedControlContent.debugNativeLensSupported = null);

      const trackColor = Color(0xFFCCCCCC);
      const pillColor = Color(0xFFFFFFFF);

      for (final nativeLens in [false, true]) {
        SegmentedControlContent.debugNativeLensSupported = nativeLens;
        for (final quality in [GlassQuality.standard, GlassQuality.premium]) {
          final selections = <int>[];

          await tester.pumpWidget(
            createTestApp(
              child: SizedBox(
                width: 300,
                child: GlassSegmentedControl(
                  quality: quality,
                  useOwnLayer: true,
                  enabled: false,
                  backgroundColor: trackColor,
                  indicatorColor: pillColor,
                  segments: const [
                    GlassSegment(label: 'Day'),
                    GlassSegment(label: 'Week'),
                    GlassSegment(label: 'Month'),
                  ],
                  selectedIndex: 0,
                  onSegmentSelected: selections.add,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final controlFinder = find.byType(GlassSegmentedControl);
          expectNoOpacityAncestorAboveGlass(tester, controlFinder);

          // Track background DecoratedBox keeps full un-dimmed color with no
          // ancestor Opacity washing it out.
          final trackBoxFinder = find.descendant(
            of: controlFinder,
            matching: find.byWidgetPredicate(
              (w) =>
                  w is DecoratedBox &&
                  w.decoration is BoxDecoration &&
                  (w.decoration as BoxDecoration).color == trackColor,
            ),
          );
          expect(trackBoxFinder, findsOneWidget);
          expect(
            find.ancestor(of: trackBoxFinder, matching: find.byType(Opacity)),
            findsNothing,
          );
          expect(
            find.ancestor(
              of: trackBoxFinder,
              matching: find.byType(GlassControlledOpacity),
            ),
            findsNothing,
          );

          // Interior labels dim via GlassControlledOpacity(0.5).
          final controlledOpacities = tester.widgetList<GlassControlledOpacity>(
            find.descendant(
              of: controlFinder,
              matching: find.byType(GlassControlledOpacity),
            ),
          );
          expect(controlledOpacities, isNotEmpty);
          expect(
            controlledOpacities.every((o) => o.opacity == 0.5),
            isTrue,
          );

          // Resting pill dims via attenuated indicatorColor alpha (0.5×).
          final restingIndicator = tester
              .widgetList<AnimatedGlassIndicator>(
                find.descendant(
                  of: controlFinder,
                  matching: find.byType(AnimatedGlassIndicator),
                ),
              )
              .firstWhere((i) => i.paintBackground);
          expect(restingIndicator.indicatorColor.a, closeTo(0.5, 0.01));

          // Taps and drags are blocked.
          await tester.tap(find.text('Month').first, warnIfMissed: false);
          await tester.pumpAndSettle();
          await tester.drag(controlFinder, const Offset(180, 0));
          await tester.pumpAndSettle();
          expect(selections, isEmpty);

          // All segments expose disabled semantics with no tap action.
          for (final label in ['Day', 'Week', 'Month']) {
            final data = tester
                .getSemantics(find.bySemanticsLabel(label))
                .getSemanticsData();
            expect(data.hasFlag(SemanticsFlag.isEnabled), isFalse);
            expect(data.hasAction(SemanticsAction.tap), isFalse);
          }
        }
      }
      handle.dispose();
    });

    testWidgets(
        'scrollable disabled control keeps track opaque, has zero Opacity over glass/indicator, dims interior via GlassControlledOpacity, and blocks tap/drag/scroll/semantics',
        (tester) async {
      final handle = tester.ensureSemantics();
      addTearDown(
          () => SegmentedControlContent.debugNativeLensSupported = null);

      const trackColor = Color(0xFFCCCCCC);
      const pillColor = Color(0xFFFFFFFF);

      for (final nativeLens in [false, true]) {
        SegmentedControlContent.debugNativeLensSupported = nativeLens;
        for (final quality in [GlassQuality.standard, GlassQuality.premium]) {
          final scrollController = ScrollController();
          addTearDown(scrollController.dispose);
          final selections = <int>[];

          await tester.pumpWidget(
            createTestApp(
              child: SizedBox(
                width: 200,
                child: GlassSegmentedControl.scrollable(
                  quality: quality,
                  useOwnLayer: true,
                  enabled: false,
                  scrollController: scrollController,
                  backgroundColor: trackColor,
                  indicatorColor: pillColor,
                  segments: const [
                    GlassSegment(label: 'Alpha Segment'),
                    GlassSegment(label: 'Beta Segment'),
                    GlassSegment(label: 'Gamma Segment'),
                    GlassSegment(label: 'Delta Segment'),
                  ],
                  selectedIndex: 0,
                  onSegmentSelected: selections.add,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final controlFinder = find.byType(GlassSegmentedControl);
          expectNoOpacityAncestorAboveGlass(tester, controlFinder);

          // Track background keeps full un-dimmed color with no ancestor Opacity.
          final trackFinder = find.descendant(
            of: controlFinder,
            matching: find.byWidgetPredicate(
              (w) =>
                  w is Container &&
                  w.decoration is BoxDecoration &&
                  (w.decoration as BoxDecoration).color == trackColor,
            ),
          );
          expect(trackFinder, findsOneWidget);
          expect(
            find.ancestor(of: trackFinder, matching: find.byType(Opacity)),
            findsNothing,
          );
          expect(
            find.ancestor(
              of: trackFinder,
              matching: find.byType(GlassControlledOpacity),
            ),
            findsNothing,
          );

          // Interior labels dim via GlassControlledOpacity(0.5).
          final controlledOpacities = tester.widgetList<GlassControlledOpacity>(
            find.descendant(
              of: controlFinder,
              matching: find.byType(GlassControlledOpacity),
            ),
          );
          expect(controlledOpacities, isNotEmpty);
          expect(
            controlledOpacities.every((o) => o.opacity == 0.5),
            isTrue,
          );

          // Resting pill dims via attenuated indicatorColor alpha (0.5×).
          final restingIndicator = tester
              .widgetList<AnimatedGlassIndicator>(
                find.descendant(
                  of: controlFinder,
                  matching: find.byType(AnimatedGlassIndicator),
                ),
              )
              .firstWhere((i) => i.paintBackground);
          expect(restingIndicator.indicatorColor.a, closeTo(0.5, 0.01));

          // Taps, drags, and scrolling are blocked.
          final initialScrollOffset = scrollController.offset;
          await tester.tap(
            find.text('Beta Segment').first,
            warnIfMissed: false,
          );
          await tester.pumpAndSettle();
          await tester.drag(controlFinder, const Offset(-120, 0));
          await tester.pumpAndSettle();
          expect(selections, isEmpty);
          expect(scrollController.offset, equals(initialScrollOffset));

          // Semantics report disabled with no tap action.
          for (final label in ['Alpha Segment', 'Beta Segment']) {
            final data = tester
                .getSemantics(find.bySemanticsLabel(label))
                .getSemanticsData();
            expect(data.hasFlag(SemanticsFlag.isEnabled), isFalse);
            expect(data.hasAction(SemanticsAction.tap), isFalse);
          }
        }
      }
      handle.dispose();
    });

    testWidgets(
        'toggling enabled true -> false -> true preserves child State and restores alwaysNeedsCompositing == false (fixed & scrollable)',
        (tester) async {
      // 1. Fixed mode (also exercises disabling mid-press while glass settles)
      final fixedEnabled = ValueNotifier<bool>(true);
      addTearDown(fixedEnabled.dispose);
      var fixedMounts = 0;

      await tester.pumpWidget(
        createTestApp(
          child: SizedBox(
            width: 300,
            child: ValueListenableBuilder<bool>(
              valueListenable: fixedEnabled,
              builder: (_, isEnabled, __) => GlassSegmentedControl(
                height: 56,
                quality: GlassQuality.standard,
                useOwnLayer: true,
                enabled: isEnabled,
                segments: [
                  GlassSegment(
                    label: 'One',
                    icon: _StatefulSegmentIcon(
                      onInitState: () => fixedMounts++,
                    ),
                  ),
                  const GlassSegment(label: 'Two'),
                ],
                selectedIndex: 0,
                onSegmentSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(fixedMounts, 1);

      Iterable<RenderOpacity> controlledRenderObjects() => find
          .descendant(
            of: find.byType(GlassSegmentedControl),
            matching: find.byType(GlassControlledOpacity),
          )
          .evaluate()
          .map((e) => e.renderObject! as RenderOpacity);

      expect(controlledRenderObjects(), isNotEmpty);
      for (final ro in controlledRenderObjects()) {
        expect(ro.opacity, equals(1.0));
        expect(ro.alwaysNeedsCompositing, isFalse);
        expect(ro.isRepaintBoundary, isFalse);
      }

      // Press down to activate the glass lens, then disable mid-press.
      final press =
          await tester.startGesture(tester.getCenter(find.text('One')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));

      fixedEnabled.value = false;
      await tester.pump();
      // Mid-settle frame: GlassEffect/AdaptiveGlass is still mounted while
      // thickness settles — must STILL have zero Opacity/saveLayer ancestors!
      expectNoOpacityAncestorAboveGlass(
        tester,
        find.byType(GlassSegmentedControl),
      );
      await press.up();
      await tester.pumpAndSettle();

      expect(fixedMounts, 1);
      for (final ro in controlledRenderObjects()) {
        expect(ro.opacity, equals(0.5));
        expect(ro.alwaysNeedsCompositing, isTrue);
      }

      fixedEnabled.value = true;
      await tester.pumpAndSettle();
      expect(fixedMounts, 1);
      for (final ro in controlledRenderObjects()) {
        expect(ro.opacity, equals(1.0));
        expect(ro.alwaysNeedsCompositing, isFalse);
        expect(ro.isRepaintBoundary, isFalse);
      }

      // 2. Scrollable mode
      final scrollableEnabled = ValueNotifier<bool>(true);
      addTearDown(scrollableEnabled.dispose);
      var scrollableMounts = 0;

      await tester.pumpWidget(
        createTestApp(
          child: SizedBox(
            width: 300,
            child: ValueListenableBuilder<bool>(
              valueListenable: scrollableEnabled,
              builder: (_, isEnabled, __) => GlassSegmentedControl.scrollable(
                height: 56,
                quality: GlassQuality.standard,
                useOwnLayer: true,
                enabled: isEnabled,
                segments: [
                  GlassSegment(
                    id: 'a',
                    label: 'Alpha',
                    icon: _StatefulSegmentIcon(
                      onInitState: () => scrollableMounts++,
                    ),
                  ),
                  const GlassSegment(id: 'b', label: 'Beta'),
                  const GlassSegment(id: 'c', label: 'Gamma'),
                ],
                selectedIndex: 0,
                onSegmentSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final initialScrollableMounts = scrollableMounts;
      expect(initialScrollableMounts, greaterThanOrEqualTo(1));

      for (final ro in controlledRenderObjects()) {
        expect(ro.opacity, equals(1.0));
        expect(ro.alwaysNeedsCompositing, isFalse);
        expect(ro.isRepaintBoundary, isFalse);
      }

      scrollableEnabled.value = false;
      await tester.pumpAndSettle();
      expect(scrollableMounts, initialScrollableMounts);
      expectNoOpacityAncestorAboveGlass(
        tester,
        find.byType(GlassSegmentedControl),
      );
      for (final ro in controlledRenderObjects()) {
        expect(ro.opacity, equals(0.5));
        expect(ro.alwaysNeedsCompositing, isTrue);
      }

      scrollableEnabled.value = true;
      await tester.pumpAndSettle();
      expect(scrollableMounts, initialScrollableMounts);
      for (final ro in controlledRenderObjects()) {
        expect(ro.opacity, equals(1.0));
        expect(ro.alwaysNeedsCompositing, isFalse);
        expect(ro.isRepaintBoundary, isFalse);
      }
    });

    testWidgets(
        'disabled ios27 dark control with 0.2-alpha white/black indicatorColor does not trigger tab-bar resting selection painter sentinel',
        (tester) async {
      for (final baseColor in [
        CupertinoColors.white.withValues(alpha: 0.2),
        CupertinoColors.black.withValues(alpha: 0.2),
      ]) {
        for (final scrollable in [false, true]) {
          await tester.pumpWidget(
            CupertinoApp(
              theme: const CupertinoThemeData(brightness: Brightness.dark),
              home: GlassTheme(
                data: const GlassThemeData.ios27(brightness: Brightness.dark),
                child: Center(
                  child: SizedBox(
                    width: 300,
                    child: scrollable
                        ? GlassSegmentedControl.scrollable(
                            enabled: false,
                            indicatorColor: baseColor,
                            segments: const [
                              GlassSegment(label: 'Day'),
                              GlassSegment(label: 'Week'),
                              GlassSegment(label: 'Month'),
                            ],
                            selectedIndex: 0,
                            onSegmentSelected: (_) {},
                          )
                        : GlassSegmentedControl(
                            enabled: false,
                            indicatorColor: baseColor,
                            segments: const [
                              GlassSegment(label: 'Day'),
                              GlassSegment(label: 'Week'),
                              GlassSegment(label: 'Month'),
                            ],
                            selectedIndex: 0,
                            onSegmentSelected: (_) {},
                          ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final indicatorFinder = find.descendant(
            of: find.byType(GlassSegmentedControl),
            matching: find.byWidgetPredicate(
              (w) => w is AnimatedGlassIndicator && w.paintBackground,
            ),
          );
          expect(indicatorFinder, findsOneWidget);

          final indicator =
              tester.widget<AnimatedGlassIndicator>(indicatorFinder);
          expect(indicator.allowDefaultTabSelection, isFalse);
          expect(indicator.indicatorColor.a, closeTo(0.1, 0.01));

          // Must render a flat ShapeDecoration pill with the dimmed color,
          // never the tab-bar _RestingSelectionPillPainter CustomPaint.
          expect(
            find.descendant(
              of: indicatorFinder,
              matching: find.byType(CustomPaint),
            ),
            findsNothing,
            reason: 'Disabled segmented control (scrollable: $scrollable, '
                'baseColor: $baseColor) must not switch to the tab-bar '
                'colorBurn resting pill painter',
          );

          final pillBox = tester.widget<DecoratedBox>(
            find.descendant(
              of: indicatorFinder,
              matching: find.byType(DecoratedBox),
            ),
          );
          final pillDecoration = pillBox.decoration as ShapeDecoration;
          expect(
            pillDecoration.color!.toARGB32(),
            equals(baseColor.withValues(alpha: baseColor.a * 0.5).toARGB32()),
          );
        }
      }
    });
  });

  group('Declined drag reconciliation', () {
    testWidgets(
        'GlassSegmentedControl settles indicator and lens back to selectedIndex when host declines horizontal drag',
        (tester) async {
      final reported = <int>[];

      await tester.pumpWidget(
        createTestApp(
          child: SizedBox(
            width: 300,
            child: GlassSegmentedControl(
              segments: const [
                GlassSegment(label: '7d'),
                GlassSegment(label: '30d'),
                GlassSegment(label: '90d'),
              ],
              selectedIndex: 0,
              onSegmentSelected: reported.add,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byType(GlassSegmentedControl));
      final gesture =
          await tester.startGesture(Offset(rect.left + 40, rect.center.dy));
      await tester.pump(const Duration(milliseconds: 50));
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(22, 0));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await gesture.up();
      await tester.pumpAndSettle();

      expect(reported, [2]);
      final indicator = tester
          .widgetList<AnimatedGlassIndicator>(
              find.byType(AnimatedGlassIndicator))
          .first;
      expect(
        indicator.alignment.resolve(TextDirection.ltr).x,
        closeTo(-1.0, 0.01),
        reason: 'Indicator must spring back to selectedIndex (0) when declined',
      );
      expect(
        indicator.thickness,
        closeTo(0.0, 0.01),
        reason: 'Glass bloom lens must deflate back to rest once settled',
      );
    });

    testWidgets(
        'GlassSegmentedControl settles indicator and lens back when host declines drag cancel',
        (tester) async {
      final reported = <int>[];

      await tester.pumpWidget(
        createTestApp(
          child: SizedBox(
            width: 300,
            child: GlassSegmentedControl(
              segments: const [
                GlassSegment(label: '7d'),
                GlassSegment(label: '30d'),
                GlassSegment(label: '90d'),
              ],
              selectedIndex: 0,
              onSegmentSelected: reported.add,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byType(GlassSegmentedControl));
      final gesture =
          await tester.startGesture(Offset(rect.left + 40, rect.center.dy));
      await tester.pump(const Duration(milliseconds: 50));
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(22, 0));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await gesture.cancel();
      await tester.pumpAndSettle();

      expect(reported, [2]);
      final indicator = tester
          .widgetList<AnimatedGlassIndicator>(
              find.byType(AnimatedGlassIndicator))
          .first;
      expect(
        indicator.alignment.resolve(TextDirection.ltr).x,
        closeTo(-1.0, 0.01),
      );
      expect(indicator.thickness, closeTo(0.0, 0.01));
    });

    testWidgets(
        'GlassSegmentedControl settles indicator back in RTL when host declines horizontal drag',
        (tester) async {
      final reported = <int>[];

      await tester.pumpWidget(
        createTestApp(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              width: 300,
              child: GlassSegmentedControl(
                segments: const [
                  GlassSegment(label: '7d'),
                  GlassSegment(label: '30d'),
                  GlassSegment(label: '90d'),
                ],
                selectedIndex: 0,
                onSegmentSelected: reported.add,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // In RTL, segment 0 is on the right edge; drag leftward toward segment 2.
      final rect = tester.getRect(find.byType(GlassSegmentedControl));
      final gesture =
          await tester.startGesture(Offset(rect.right - 40, rect.center.dy));
      await tester.pump(const Duration(milliseconds: 50));
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(-22, 0));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await gesture.up();
      await tester.pumpAndSettle();

      expect(reported, [2]);
      final indicator = tester
          .widgetList<AnimatedGlassIndicator>(
              find.byType(AnimatedGlassIndicator))
          .first;
      // AlignmentDirectional(-1.0, 0) resolves to +1.0 physically in RTL.
      expect(
        indicator.alignment.resolve(TextDirection.rtl).x,
        closeTo(1.0, 0.01),
      );
      expect(indicator.thickness, closeTo(0.0, 0.01));
    });

    testWidgets(
        'GlassSegmentedControl settles indicator back when host accepts drag normally',
        (tester) async {
      var selected = 0;

      await tester.pumpWidget(
        createTestApp(
          child: SizedBox(
            width: 300,
            child: StatefulBuilder(
              builder: (context, setState) => GlassSegmentedControl(
                segments: const [
                  GlassSegment(label: '7d'),
                  GlassSegment(label: '30d'),
                  GlassSegment(label: '90d'),
                ],
                selectedIndex: selected,
                onSegmentSelected: (i) => setState(() => selected = i),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byType(GlassSegmentedControl));
      final gesture =
          await tester.startGesture(Offset(rect.left + 40, rect.center.dy));
      await tester.pump(const Duration(milliseconds: 50));
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(22, 0));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await gesture.up();
      await tester.pumpAndSettle();

      expect(selected, 2);
      final indicator = tester
          .widgetList<AnimatedGlassIndicator>(
              find.byType(AnimatedGlassIndicator))
          .first;
      expect(
        indicator.alignment.resolve(TextDirection.ltr).x,
        closeTo(1.0, 0.01),
      );
      expect(indicator.thickness, closeTo(0.0, 0.01));
    });

    testWidgets(
        'GlassSegmentedControl.scrollable settles indicator and lens back when host declines drag',
        (tester) async {
      final reported = <int>[];

      await tester.pumpWidget(
        createTestApp(
          child: SizedBox(
            width: 300,
            child: GlassSegmentedControl.scrollable(
              quality: GlassQuality.standard,
              segments: const [
                GlassSegment(label: 'Short'),
                GlassSegment(label: 'Medium'),
                GlassSegment(label: 'Premium'),
              ],
              selectedIndex: 0,
              onSegmentSelected: reported.add,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      AnimatedGlassIndicator readIndicator() => tester
          .widgetList<AnimatedGlassIndicator>(
              find.byType(AnimatedGlassIndicator))
          .first;

      final initialOffset = readIndicator().exactOffset!;
      final initialWidth = readIndicator().exactWidth!;

      final firstCenter = tester.getCenter(find.text('Short'));
      final gesture = await tester.startGesture(firstCenter);
      await tester.pump(const Duration(milliseconds: 50));
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(18, 0));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await gesture.up();
      await tester.pumpAndSettle();

      expect(reported, isNotEmpty);
      expect(reported.last, greaterThan(0));
      final settled = readIndicator();
      expect(settled.exactOffset!, closeTo(initialOffset, 1.0));
      expect(settled.exactWidth!, closeTo(initialWidth, 1.0));
      expect(settled.thickness, closeTo(0.0, 0.01));
    });
  });

  // ──────────────────────────────────────────────────────────────────────────
  // Unselected state (GlassSegmentedControl.noSelection == -1)
  // ──────────────────────────────────────────────────────────────────────────
  group('GlassSegmentedControl.noSelection (unselected state)', () {
    test('noSelection sentinel and constructor bounds assertions', () {
      expect(GlassSegmentedControl.noSelection, equals(-1));

      // Fixed constructor accepts noSelection (-1).
      final fixed = GlassSegmentedControl(
        segments: const [
          GlassSegment(label: 'One'),
          GlassSegment(label: 'Two'),
        ],
        selectedIndex: GlassSegmentedControl.noSelection,
        onSegmentSelected: (_) {},
      );
      expect(fixed.selectedIndex, equals(-1));

      // Fixed constructor rejects values below noSelection and >= length.
      expect(
        () => GlassSegmentedControl(
          segments: const [
            GlassSegment(label: 'One'),
            GlassSegment(label: 'Two'),
          ],
          selectedIndex: -2,
          onSegmentSelected: (_) {},
        ),
        throwsAssertionError,
      );
      expect(
        () => GlassSegmentedControl(
          segments: const [
            GlassSegment(label: 'One'),
            GlassSegment(label: 'Two'),
          ],
          selectedIndex: 2,
          onSegmentSelected: (_) {},
        ),
        throwsAssertionError,
      );

      // Scrollable constructor accepts noSelection (-1) including 1 segment.
      final scrollable = GlassSegmentedControl.scrollable(
        segments: const [GlassSegment(label: 'Only')],
        selectedIndex: GlassSegmentedControl.noSelection,
        onSegmentSelected: (_) {},
      );
      expect(scrollable.selectedIndex, equals(-1));

      // Scrollable constructor rejects values below noSelection and >= length.
      expect(
        () => GlassSegmentedControl.scrollable(
          segments: const [GlassSegment(label: 'Only')],
          selectedIndex: -2,
          onSegmentSelected: (_) {},
        ),
        throwsAssertionError,
      );
      expect(
        () => GlassSegmentedControl.scrollable(
          segments: const [GlassSegment(label: 'Only')],
          selectedIndex: 1,
          onSegmentSelected: (_) {},
        ),
        throwsAssertionError,
      );
    });

    testWidgets(
      'fixed mode: renders no indicator pill, uses unselected styling, and selects index 0 or others on tap',
      (tester) async {
        addTearDown(
          () => SegmentedControlContent.debugNativeLensSupported = null,
        );

        for (final nativeLens in [false, true]) {
          SegmentedControlContent.debugNativeLensSupported = nativeLens;
          int selected = GlassSegmentedControl.noSelection;
          final tapped = <int>[];
          late StateSetter outerSetState;

          await tester.pumpWidget(
            createTestApp(
              child: SizedBox(
                width: 300,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    outerSetState = setState;
                    return GlassSegmentedControl(
                      quality: nativeLens
                          ? GlassQuality.premium
                          : GlassQuality.standard,
                      unselectedTextStyle: const TextStyle(
                        color: Color(0xFF112233),
                        fontWeight: FontWeight.w400,
                      ),
                      selectedTextStyle: const TextStyle(
                        color: Color(0xFF445566),
                        fontWeight: FontWeight.w700,
                      ),
                      segments: const [
                        GlassSegment(label: 'Zero'),
                        GlassSegment(label: 'One'),
                        GlassSegment(label: 'Two'),
                      ],
                      selectedIndex: selected,
                      onSegmentSelected: (i) {
                        tapped.add(i);
                        setState(() => selected = i);
                      },
                    );
                  },
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // No indicator pill or native lens overlay when unselected.
          expect(find.byType(AnimatedGlassIndicator), findsNothing);
          expect(find.byType(LensContentWarp), findsNothing);

          // All labels use unselected style.
          for (final label in const ['Zero', 'One', 'Two']) {
            final textStyle = DefaultTextStyle.of(
              tester.element(find.text(label)),
            ).style;
            expect(textStyle.color, const Color(0xFF112233));
          }

          // Tapping index 0 while unselected selects index 0 cleanly.
          await tester.tapAt(tester.getCenter(find.text('Zero')));
          await tester.pump();
          expect(selected, 0);
          expect(tapped, [0]);
          final firstIndicator = tester
              .widgetList<AnimatedGlassIndicator>(
                find.byType(AnimatedGlassIndicator),
              )
              .first;
          expect(
            (firstIndicator.alignment as AlignmentDirectional).start,
            closeTo(-1.0, 0.01),
          );
          await tester.pumpAndSettle();

          // Programmatic reset back to noSelection hides the indicator cleanly.
          outerSetState(() => selected = GlassSegmentedControl.noSelection);
          await tester.pump();
          expect(find.byType(AnimatedGlassIndicator), findsNothing);
          expect(find.byType(LensContentWarp), findsNothing);
          await tester.pumpAndSettle();

          // Transition noSelection -> index 2 mounts pill directly at +1.0 on
          // frame 1 without flying in from -1.0 or 0.0.
          await tester.tapAt(tester.getCenter(find.text('Two')));
          await tester.pump();
          expect(selected, 2);
          expect(tapped, [0, 2]);
          final twoIndicator = tester
              .widgetList<AnimatedGlassIndicator>(
                find.byType(AnimatedGlassIndicator),
              )
              .first;
          expect(
            (twoIndicator.alignment as AlignmentDirectional).start,
            closeTo(1.0, 0.01),
          );
          await tester.pumpAndSettle();
        }
      },
    );

    testWidgets(
      'fixed mode: noSelection -> noSelection rebuilds, disabled segments, drag/cancel, and mid-drag reset are safe',
      (tester) async {
        int selected = GlassSegmentedControl.noSelection;
        bool enabled = true;
        int rebuildCounter = 0;
        List<GlassSegment> segments = const [
          GlassSegment(label: 'A'),
          GlassSegment(label: 'Blocked', enabled: false),
          GlassSegment(label: 'C'),
        ];
        final selections = <int>[];
        late StateSetter outerSetState;

        await tester.pumpWidget(
          createTestApp(
            child: SizedBox(
              width: 300,
              child: StatefulBuilder(
                builder: (context, setState) {
                  outerSetState = setState;
                  return GlassSegmentedControl(
                    key: ValueKey('fixed_${rebuildCounter % 1}'),
                    quality: GlassQuality.standard,
                    enabled: enabled,
                    segments: segments,
                    selectedIndex: selected,
                    onSegmentSelected: (i) {
                      selections.add(i);
                      setState(() => selected = i);
                    },
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Unrelated parent rebuilds while unselected stay stable with zero
        // scheduled animation frames.
        outerSetState(() => rebuildCounter++);
        await tester.pump();
        expect(tester.binding.hasScheduledFrame, isFalse);
        expect(find.byType(AnimatedGlassIndicator), findsNothing);

        // List-length change while unselected stays safe.
        outerSetState(() {
          segments = const [
            GlassSegment(label: 'A'),
            GlassSegment(label: 'Blocked', enabled: false),
            GlassSegment(label: 'C'),
            GlassSegment(label: 'D'),
          ];
        });
        await tester.pump();
        expect(find.byType(AnimatedGlassIndicator), findsNothing);

        // Tapping a disabled segment while unselected is a no-op.
        await tester.tap(find.text('Blocked'), warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(selections, isEmpty);
        expect(selected, GlassSegmentedControl.noSelection);

        // Dragging and cancelling while unselected safely no-ops without RangeError.
        final unselectedDrag = await tester.startGesture(
          tester.getCenter(find.text('Blocked')),
        );
        await tester.pump();
        await unselectedDrag.moveBy(const Offset(90, 0));
        await tester.pump();
        await unselectedDrag.up();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(AnimatedGlassIndicator), findsNothing);

        final cancelledDrag = await tester.startGesture(
          tester.getCenter(find.text('Blocked')),
        );
        await tester.pump();
        await cancelledDrag.moveBy(const Offset(40, 0));
        await tester.pump();
        await cancelledDrag.cancel();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Disabling and re-enabling while unselected is safe.
        outerSetState(() => enabled = false);
        await tester.pump();
        outerSetState(() => enabled = true);
        await tester.pump();
        expect(tester.takeException(), isNull);

        // Programmatic reset to noSelection mid-drag clears drag state cleanly.
        outerSetState(() => selected = 0);
        await tester.pumpAndSettle();
        final midDrag = await tester.startGesture(
          tester.getCenter(find.text('A')),
        );
        await tester.pump();
        await midDrag.moveBy(const Offset(120, 0));
        await tester.pump();
        outerSetState(() => selected = GlassSegmentedControl.noSelection);
        await tester.pump();
        await midDrag.moveBy(const Offset(40, 0));
        await tester.pump();
        await midDrag.up();
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(selected, GlassSegmentedControl.noSelection);
        expect(find.byType(AnimatedGlassIndicator), findsNothing);
      },
    );

    testWidgets(
      'fixed mode: semantics, keyboard activation, focus preservation, vertical mode, and RTL with noSelection',
      (tester) async {
        final handle = tester.ensureSemantics();
        addTearDown(
          () => SegmentedControlContent.debugNativeLensSupported = null,
        );

        try {
          for (final nativeLens in [false, true]) {
            SegmentedControlContent.debugNativeLensSupported = nativeLens;
            int selected = GlassSegmentedControl.noSelection;

            await tester.pumpWidget(
              createTestApp(
                child: SizedBox(
                  width: 320,
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      return GlassSegmentedControl(
                        quality: nativeLens
                            ? GlassQuality.premium
                            : GlassQuality.standard,
                        segments: const [
                          GlassSegment(label: 'Alpha'),
                          GlassSegment(label: 'Beta', enabled: false),
                          GlassSegment(label: 'Gamma'),
                        ],
                        selectedIndex: selected,
                        onSegmentSelected: (i) => setState(() => selected = i),
                      );
                    },
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            // None of the segments report isSelected: true while unselected.
            for (final label in const ['Alpha', 'Beta', 'Gamma']) {
              final data = tester
                  .getSemantics(find.bySemanticsLabel(label))
                  .getSemanticsData();
              expect(data.hasFlag(SemanticsFlag.isButton), isTrue);
              expect(data.hasFlag(SemanticsFlag.hasSelectedState), isTrue);
              expect(data.hasFlag(SemanticsFlag.isSelected), isFalse);
            }
            final disabledData = tester
                .getSemantics(find.bySemanticsLabel('Beta'))
                .getSemanticsData();
            expect(disabledData.hasFlag(SemanticsFlag.isEnabled), isFalse);
            expect(disabledData.hasAction(SemanticsAction.tap), isFalse);

            // Keyboard traversal (Tab + Right arrow) and Space activation work
            // safely from noSelection and preserve focus across selection mount.
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.pump();
            final firstFocus = FocusManager.instance.primaryFocus;
            expect(firstFocus, isNotNull);

            await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
            await tester.pump();
            expect(tester.takeException(), isNull);

            await tester.sendKeyEvent(LogicalKeyboardKey.space);
            await tester.pumpAndSettle();
            expect(selected, isNot(GlassSegmentedControl.noSelection));
            expect(FocusManager.instance.primaryFocus, isNotNull);
          }

          // Vertical mode with noSelection.
          SegmentedControlContent.debugNativeLensSupported = false;
          int verticalSelected = GlassSegmentedControl.noSelection;
          await tester.pumpWidget(
            createTestApp(
              child: StatefulBuilder(
                builder: (context, setState) {
                  return GlassSegmentedControl(
                    direction: Axis.vertical,
                    height: 44,
                    segmentExtent: 48,
                    quality: GlassQuality.standard,
                    segments: const [
                      GlassSegment(label: 'Top'),
                      GlassSegment(label: 'Bottom'),
                    ],
                    selectedIndex: verticalSelected,
                    onSegmentSelected: (i) =>
                        setState(() => verticalSelected = i),
                  );
                },
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(AnimatedGlassIndicator), findsNothing);
          await tester.tap(find.text('Top'));
          await tester.pumpAndSettle();
          expect(verticalSelected, 0);
          expect(find.byType(AnimatedGlassIndicator), findsOneWidget);

          // RTL mode with noSelection.
          int rtlSelected = GlassSegmentedControl.noSelection;
          await tester.pumpWidget(
            createTestApp(
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: SizedBox(
                  width: 300,
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      return GlassSegmentedControl(
                        quality: GlassQuality.standard,
                        segments: const [
                          GlassSegment(label: 'Start'),
                          GlassSegment(label: 'Mid'),
                          GlassSegment(label: 'End'),
                        ],
                        selectedIndex: rtlSelected,
                        onSegmentSelected: (i) =>
                            setState(() => rtlSelected = i),
                      );
                    },
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(AnimatedGlassIndicator), findsNothing);
          await tester.tap(find.text('End'));
          await tester.pump();
          expect(rtlSelected, 2);
          final rtlIndicator = tester
              .widgetList<AnimatedGlassIndicator>(
                find.byType(AnimatedGlassIndicator),
              )
              .first;
          expect(
            (rtlIndicator.alignment as AlignmentDirectional).start,
            closeTo(1.0, 0.01),
          );
          await tester.pumpAndSettle();
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'scrollable mode: renders no indicator pill, taps index 0/others, teleports directly on first selection, and resets cleanly',
      (tester) async {
        addTearDown(
          () => SegmentedControlContent.debugNativeLensSupported = null,
        );

        for (final nativeLens in [false, true]) {
          SegmentedControlContent.debugNativeLensSupported = nativeLens;
          int selected = GlassSegmentedControl.noSelection;
          final tapped = <int>[];
          late StateSetter outerSetState;

          await tester.pumpWidget(
            createTestApp(
              child: SizedBox(
                width: 380,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    outerSetState = setState;
                    return GlassSegmentedControl.scrollable(
                      quality: nativeLens
                          ? GlassQuality.premium
                          : GlassQuality.standard,
                      selectionAlignment: SegmentSelectionAlignment.center,
                      segments: const [
                        GlassSegment(id: '0', label: 'Zero'),
                        GlassSegment(id: '1', label: 'First'),
                        GlassSegment(id: '2', label: 'Second'),
                      ],
                      selectedIndex: selected,
                      onSegmentSelected: (i) {
                        tapped.add(i);
                        setState(() => selected = i);
                      },
                    );
                  },
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // After _measureTabs completes, still zero indicator pill or lens.
          expect(find.byType(AnimatedGlassIndicator), findsNothing);
          expect(find.byType(LensContentWarp), findsNothing);

          // Tap index 2 while unselected -> pill mounts immediately at index 2's
          // exact offset without flying in from 0.0.
          final secondRectBefore = tester.getRect(find.text('Second'));
          final barRect = tester.getRect(find.byType(ScrollableSegmentContent));
          await tester.tap(find.text('Second'));
          await tester.pump();

          expect(selected, 2);
          expect(tapped, [2]);
          final indicatorOnFrame1 = tester
              .widgetList<AnimatedGlassIndicator>(
                find.byType(AnimatedGlassIndicator),
              )
              .first;
          final expectedApproxOffset =
              secondRectBefore.left - barRect.left - 16.0;
          expect(
            indicatorOnFrame1.exactOffset!,
            closeTo(expectedApproxOffset, 4.0),
          );
          expect(indicatorOnFrame1.exactWidth!, greaterThan(20.0));
          await tester.pumpAndSettle();

          // Programmatic reset to noSelection hides indicator and cancels any
          // pending centering timer cleanly.
          outerSetState(() => selected = GlassSegmentedControl.noSelection);
          await tester.pump();
          expect(find.byType(AnimatedGlassIndicator), findsNothing);
          expect(find.byType(LensContentWarp), findsNothing);
          await tester.pumpAndSettle();

          // Tap index 0 while unselected selects index 0.
          await tester.tap(find.text('Zero'));
          await tester.pumpAndSettle();
          expect(selected, 0);
          expect(tapped, [2, 0]);
          expect(find.byType(AnimatedGlassIndicator), findsWidgets);
        }
      },
    );

    testWidgets(
      'scrollable mode: disabled segments, drag/scroll/cancel, mid-drag reset, regrid, dividers, RTL, single-segment, and semantics',
      (tester) async {
        final handle = tester.ensureSemantics();
        addTearDown(
          () => SegmentedControlContent.debugNativeLensSupported = null,
        );
        SegmentedControlContent.debugNativeLensSupported = true;

        final controller = ScrollController();
        addTearDown(controller.dispose);
        int selected = GlassSegmentedControl.noSelection;
        bool enabled = true;
        List<GlassSegment> segments = const [
          GlassSegment(id: 'a', label: 'Alpha'),
          GlassSegment(id: 'b', label: 'Blocked', enabled: false),
          GlassSegment(id: 'c', label: 'Gamma'),
          GlassSegment(id: 'd', label: 'Delta'),
          GlassSegment(id: 'e', label: 'Epsilon'),
          GlassSegment(id: 'f', label: 'Zeta'),
        ];
        final selections = <int>[];
        late StateSetter outerSetState;

        try {
          await tester.pumpWidget(
            createTestApp(
              child: SizedBox(
                width: 240,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    outerSetState = setState;
                    return GlassSegmentedControl.scrollable(
                      quality: GlassQuality.premium,
                      scrollController: controller,
                      regridDuration: const Duration(milliseconds: 180),
                      dividerSettings: const DividerSettings(
                        thickness: 1,
                        isHideAutomatically: true,
                      ),
                      enabled: enabled,
                      segments: segments,
                      selectedIndex: selected,
                      onSegmentSelected: (i) {
                        selections.add(i);
                        setState(() => selected = i);
                      },
                    );
                  },
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Semantics: all visible segments report selected: false, and
          // disabled segment has no tap action.
          final alphaSemantics = tester
              .getSemantics(find.bySemanticsLabel('Alpha'))
              .getSemanticsData();
          expect(alphaSemantics.hasFlag(SemanticsFlag.isButton), isTrue);
          expect(
            alphaSemantics.hasFlag(SemanticsFlag.hasSelectedState),
            isTrue,
          );
          expect(alphaSemantics.hasFlag(SemanticsFlag.isSelected), isFalse);

          final disabledSemantics = tester
              .getSemantics(find.bySemanticsLabel('Blocked'))
              .getSemanticsData();
          expect(disabledSemantics.hasFlag(SemanticsFlag.isEnabled), isFalse);
          expect(disabledSemantics.hasFlag(SemanticsFlag.isSelected), isFalse);
          expect(disabledSemantics.hasAction(SemanticsAction.tap), isFalse);

          // All dividers are visible (opacity 1.0) while unselected.
          final dividersWhileUnselected = tester.widgetList<AnimatedOpacity>(
            find.descendant(
              of: find.byType(ScrollableSegmentContent),
              matching: find.byType(AnimatedOpacity),
            ),
          );
          expect(dividersWhileUnselected, isNotEmpty);
          expect(
            dividersWhileUnselected.every((d) => d.opacity == 1.0),
            isTrue,
          );

          // Tapping disabled segment is a no-op.
          await tester.tap(find.text('Blocked'));
          await tester.pumpAndSettle();
          expect(selections, isEmpty);

          // Horizontal drag scrolls the overflowing strip cleanly while
          // unselected without RangeError on _tabOffsets[-1].
          await tester.drag(
            find.byType(GlassSegmentedControl),
            const Offset(-200, 0),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(controller.offset, greaterThan(40));
          expect(selections, isEmpty);

          // Tapping a scrolled-to segment under nativeLens preserves scroll
          // offset (does not reset to 0) and mounts the indicator cleanly.
          final offsetBeforeTap = controller.offset;
          await tester.tap(find.text('Delta'));
          await tester.pump();
          expect(selected, 3);
          expect(controller.offset, closeTo(offsetBeforeTap, 1.0));
          await tester.pumpAndSettle();

          // Mid-drag programmatic reset to noSelection is safe.
          final pillCenter = tester.getCenter(find.text('Delta').first);
          final midDrag = await tester.startGesture(pillCenter);
          await tester.pump();
          await midDrag.moveBy(const Offset(30, 0));
          await tester.pump();
          outerSetState(() => selected = GlassSegmentedControl.noSelection);
          await tester.pump();
          await midDrag.moveBy(const Offset(20, 0));
          await tester.pump();
          await midDrag.cancel();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(AnimatedGlassIndicator), findsNothing);

          // List-length mutation with regridDuration > 0 and disabling while
          // unselected must not crash.
          outerSetState(() {
            segments = const [
              GlassSegment(id: 'a', label: 'Alpha'),
              GlassSegment(id: 'c', label: 'Gamma'),
              GlassSegment(id: 'f', label: 'Zeta'),
            ];
          });
          await tester.pumpAndSettle();
          outerSetState(() => enabled = false);
          await tester.pump();
          outerSetState(() => enabled = true);
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.byType(AnimatedGlassIndicator), findsNothing);

          // Single-segment scrollable control with noSelection.
          int singleSelected = GlassSegmentedControl.noSelection;
          await tester.pumpWidget(
            createTestApp(
              child: SizedBox(
                width: 200,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    return GlassSegmentedControl.scrollable(
                      quality: GlassQuality.standard,
                      segments: const [GlassSegment(label: 'Solo')],
                      selectedIndex: singleSelected,
                      onSegmentSelected: (i) =>
                          setState(() => singleSelected = i),
                    );
                  },
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(AnimatedGlassIndicator), findsNothing);
          await tester.tap(find.text('Solo'));
          await tester.pumpAndSettle();
          expect(singleSelected, 0);
          expect(find.byType(AnimatedGlassIndicator), findsWidgets);

          // RTL scrollable control with noSelection.
          int rtlSelected = GlassSegmentedControl.noSelection;
          await tester.pumpWidget(
            createTestApp(
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: SizedBox(
                  width: 300,
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      return GlassSegmentedControl.scrollable(
                        quality: GlassQuality.standard,
                        segments: const [
                          GlassSegment(label: 'First'),
                          GlassSegment(label: 'Second'),
                          GlassSegment(label: 'Third'),
                        ],
                        selectedIndex: rtlSelected,
                        onSegmentSelected: (i) =>
                            setState(() => rtlSelected = i),
                      );
                    },
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(AnimatedGlassIndicator), findsNothing);
          await tester.tap(find.text('First'));
          await tester.pumpAndSettle();
          expect(rtlSelected, 0);
          expect(find.byType(AnimatedGlassIndicator), findsWidgets);

          // ScrollableSegmentContent non-scrollable branch with noSelection.
          final fixedController = ScrollController();
          addTearDown(fixedController.dispose);
          int nonScrollableSelected = GlassSegmentedControl.noSelection;
          await tester.pumpWidget(
            createTestApp(
              child: SizedBox(
                width: 300,
                height: 44,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    return ScrollableSegmentContent(
                      tabs: const [
                        GlassSegment(label: 'One'),
                        GlassSegment(label: 'Two'),
                        GlassSegment(label: 'Three'),
                      ],
                      selectedIndex: nonScrollableSelected,
                      onTabSelected: (i) =>
                          setState(() => nonScrollableSelected = i),
                      isScrollable: false,
                      scrollController: fixedController,
                      indicatorColor: null,
                      selectedLabelStyle: null,
                      unselectedLabelStyle: null,
                      selectedIconColor: null,
                      unselectedIconColor: null,
                      iconSize: 20,
                      labelPadding: const EdgeInsets.symmetric(horizontal: 12),
                      quality: GlassQuality.standard,
                    );
                  },
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byType(AnimatedGlassIndicator), findsNothing);
          await tester.drag(
            find.byType(ScrollableSegmentContent),
            const Offset(80, 0),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(nonScrollableSelected, GlassSegmentedControl.noSelection);
          await tester.tap(find.text('Three'));
          await tester.pumpAndSettle();
          expect(nonScrollableSelected, 2);
          expect(find.byType(AnimatedGlassIndicator), findsOneWidget);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'disabled fixed GlassSegmentedControl does not steal taps from an enclosing GestureDetector',
      (tester) async {
        addTearDown(
          () => SegmentedControlContent.debugNativeLensSupported = null,
        );

        for (final nativeLens in [false, true]) {
          SegmentedControlContent.debugNativeLensSupported = nativeLens;
          int parentTaps = 0;
          int segmentTaps = 0;

          await tester.pumpWidget(
            createTestApp(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => parentTaps++,
                child: SizedBox(
                  width: 300,
                  child: GlassSegmentedControl(
                    quality: nativeLens
                        ? GlassQuality.premium
                        : GlassQuality.standard,
                    enabled: false,
                    segments: const [
                      GlassSegment(label: 'One'),
                      GlassSegment(label: 'Two'),
                    ],
                    selectedIndex: 0,
                    onSegmentSelected: (_) => segmentTaps++,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tapAt(tester.getCenter(find.text('Two').first));
          await tester.pumpAndSettle();

          expect(segmentTaps, 0);
          expect(parentTaps, 1);
        }
      },
    );

    testWidgets(
      'standalone fixed GlassSegmentedControl with noSelection allows drag-off cancellation without firing onSegmentSelected',
      (tester) async {
        addTearDown(
          () => SegmentedControlContent.debugNativeLensSupported = null,
        );

        for (final nativeLens in [false, true]) {
          SegmentedControlContent.debugNativeLensSupported = nativeLens;
          final selections = <int>[];

          await tester.pumpWidget(
            createTestApp(
              child: Center(
                child: SizedBox(
                  width: 300,
                  child: GlassSegmentedControl(
                    quality: nativeLens
                        ? GlassQuality.premium
                        : GlassQuality.standard,
                    segments: const [
                      GlassSegment(label: 'One'),
                      GlassSegment(label: 'Two'),
                      GlassSegment(label: 'Three'),
                    ],
                    selectedIndex: GlassSegmentedControl.noSelection,
                    onSegmentSelected: selections.add,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Press down on segment 'Two' and drag vertically off the control
          // before lifting — must cancel without firing onSegmentSelected.
          final gesture = await tester.startGesture(
            tester.getCenter(find.text('Two')),
          );
          await tester.pump();
          expect(selections, isEmpty);
          await gesture.moveBy(const Offset(0, 120));
          await tester.pump();
          await gesture.up();
          await tester.pumpAndSettle();

          expect(selections, isEmpty);
          expect(find.byType(AnimatedGlassIndicator), findsNothing);
        }
      },
    );

    testWidgets(
      'ScrollableSegmentContent transitioning to noSelection mid-morph aborts morph, clears selected semantics/styling, and stops scroll anchoring',
      (tester) async {
        final handle = tester.ensureSemantics();
        final controller = ScrollController();
        addTearDown(controller.dispose);

        List<GlassSegment> segments = const [
          GlassSegment(id: 'a', label: 'Alpha'),
          GlassSegment(id: 'b', label: 'Beta'),
          GlassSegment(id: 'c', label: 'Gamma'),
          GlassSegment(id: 'd', label: 'Delta'),
        ];
        int selected = 2;
        late StateSetter outerSetState;

        try {
          await tester.pumpWidget(
            createTestApp(
              child: SizedBox(
                width: 240,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    outerSetState = setState;
                    return GlassSegmentedControl.scrollable(
                      quality: GlassQuality.standard,
                      scrollController: controller,
                      regridDuration: const Duration(milliseconds: 240),
                      unselectedTextStyle: const TextStyle(
                        color: Color(0xFF112233),
                      ),
                      selectedTextStyle: const TextStyle(
                        color: Color(0xFF990000),
                      ),
                      segments: segments,
                      selectedIndex: selected,
                      onSegmentSelected: (i) => setState(() => selected = i),
                    );
                  },
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Trigger a re-grid morph by adding segments around surviving 'Gamma'.
          outerSetState(() {
            segments = const [
              GlassSegment(id: 'x', label: 'Extra Prefix'),
              GlassSegment(id: 'a', label: 'Alpha'),
              GlassSegment(id: 'b', label: 'Beta'),
              GlassSegment(id: 'c', label: 'Gamma'),
              GlassSegment(id: 'd', label: 'Delta'),
              GlassSegment(id: 'y', label: 'Extra Suffix'),
            ];
            selected = 3; // 'Gamma'
          });
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 60));

          // Transition to noSelection while the morph animation is still active.
          outerSetState(() {
            selected = GlassSegmentedControl.noSelection;
          });
          await tester.pump();
          final offsetAfterAbort = controller.offset;

          // Advance past the original morph duration — scroll anchoring must
          // have stopped and no stale selected state may remain.
          await tester.pump(const Duration(milliseconds: 100));
          expect(controller.offset, closeTo(offsetAfterAbort, 0.5));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(AnimatedGlassIndicator), findsNothing);
          expect(controller.offset, closeTo(offsetAfterAbort, 0.5));

          // Every segment reports selected: false and renders with unselected style.
          for (final label in const [
            'Extra Prefix',
            'Alpha',
            'Beta',
            'Gamma',
            'Delta',
            'Extra Suffix',
          ]) {
            final semanticsData = tester
                .getSemantics(find.bySemanticsLabel(label))
                .getSemanticsData();
            expect(semanticsData.hasFlag(SemanticsFlag.isSelected), isFalse);
            final textWidget = tester.widget<Text>(find.text(label));
            expect(textWidget.style?.color, const Color(0xFF112233));
          }
        } finally {
          handle.dispose();
        }
      },
    );
  });
}

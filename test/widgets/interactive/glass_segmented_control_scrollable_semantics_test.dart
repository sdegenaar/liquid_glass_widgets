import 'package:flutter/cupertino.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/widgets/interactive/segmented_control_internal.dart';

/// `GlassSegmentedControl.scrollable` must read like the fixed control: one
/// node per segment, named once, with its selected state and a tap, and no
/// control-wide node of its own.
///
/// Each case runs on the plain path and on the native lens path
/// (`GlassQuality.premium` with shader filters), whose interactive layer sits
/// under an `Opacity(0.0)`.
void main() {
  const segments = [
    GlassSegment(label: 'Sat 11/21'),
    GlassSegment(label: '10AM', semanticLabel: '10 AM'),
    GlassSegment(label: 'Mon 11/23'),
    GlassSegment(label: 'Tue 11/24', enabled: false),
    GlassSegment(label: 'Wed 11/25'),
    GlassSegment(label: 'Thu 11/26'),
  ];

  tearDown(() => SegmentedControlContent.debugNativeLensSupported = null);

  for (final nativeLens in [false, true]) {
    group(nativeLens ? 'native lens' : 'plain', () {
      Future<List<int>> pump(
        WidgetTester tester, {
        List<GlassSegment> segments = segments,
        int selectedIndex = 1,
      }) async {
        SegmentedControlContent.debugNativeLensSupported = nativeLens;
        final picked = <int>[];
        await tester.pumpWidget(CupertinoApp(
          home: CupertinoPageScaffold(
            child: Center(
              child: SizedBox(
                width: 340,
                child: GlassSegmentedControl.scrollable(
                  segments: segments,
                  selectedIndex: selectedIndex,
                  onSegmentSelected: picked.add,
                  quality:
                      nativeLens ? GlassQuality.premium : GlassQuality.standard,
                ),
              ),
            ),
          ),
        ));
        await tester.pumpAndSettle();
        return picked;
      }

      Iterable<SemanticsNode> allNodes() =>
          find.semantics.byPredicate((_) => true).evaluate();

      testWidgets('each segment is one node, named once', (tester) async {
        final handle = tester.ensureSemantics();
        await pump(tester);

        final buttons = [
          for (final node in allNodes())
            if (node.hasFlag(SemanticsFlag.isButton)) node.label,
        ];
        expect(buttons, [
          'Sat 11/21',
          '10 AM',
          'Mon 11/23',
          'Tue 11/24',
          'Wed 11/25',
          'Thu 11/26',
        ]);
        // A semantic label replaces the visible text rather than joining it.
        expect(find.bySemanticsLabel(RegExp('10AM')), findsNothing);
        handle.dispose();
      });

      testWidgets('a segment reports whether it is selected', (tester) async {
        final handle = tester.ensureSemantics();
        await pump(tester);

        expect(
          tester.getSemantics(find.bySemanticsLabel('10 AM')),
          matchesSemantics(
            label: '10 AM',
            isButton: true,
            hasEnabledState: true,
            isEnabled: true,
            hasSelectedState: true,
            isSelected: true,
            hasTapAction: true,
          ),
        );
        expect(
          tester.getSemantics(find.bySemanticsLabel('Sat 11/21')),
          matchesSemantics(
            label: 'Sat 11/21',
            isButton: true,
            hasEnabledState: true,
            isEnabled: true,
            hasSelectedState: true,
            hasTapAction: true,
          ),
        );
        handle.dispose();
      });

      testWidgets('a semantic tap selects that segment', (tester) async {
        final handle = tester.ensureSemantics();
        final picked = await pump(tester);

        tester.semantics.performAction(
          find.semantics.byLabel('Mon 11/23'),
          SemanticsAction.tap,
        );
        await tester.pumpAndSettle();

        expect(picked, [2]);
        handle.dispose();
      });

      testWidgets('a disabled segment offers no tap', (tester) async {
        final handle = tester.ensureSemantics();
        await pump(tester);

        final data = tester
            .getSemantics(find.bySemanticsLabel('Tue 11/24'))
            .getSemanticsData();
        expect(data.hasFlag(SemanticsFlag.isEnabled), isFalse);
        expect(data.hasAction(SemanticsAction.tap), isFalse);
        handle.dispose();
      });

      testWidgets('the control adds no unnamed node of its own',
          (tester) async {
        final handle = tester.ensureSemantics();
        await pump(tester);

        // The only unnamed node with actions is the strip's scroll view,
        // which lets a screen reader scroll to segments out of view. It
        // must not offer a tap: on the control as a whole, a tap can only
        // pick a segment by where it lands.
        final unnamed = [
          for (final node in allNodes())
            if (node.getSemanticsData() case final d
                when d.label.isEmpty && SemanticsAction.values.any(d.hasAction))
              d,
        ];
        expect(unnamed, hasLength(1));
        expect(
            unnamed.single.hasFlag(SemanticsFlag.hasImplicitScrolling), isTrue);
        expect(unnamed.single.hasAction(SemanticsAction.tap), isFalse);
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });

      testWidgets('an icon-only segment keeps its icon\'s own name',
          (tester) async {
        final handle = tester.ensureSemantics();
        await pump(
          tester,
          segments: const [
            GlassSegment(
              icon: Icon(CupertinoIcons.list_bullet, semanticLabel: 'List'),
            ),
            GlassSegment(
              icon: Icon(CupertinoIcons.square_grid_2x2, semanticLabel: 'Grid'),
            ),
          ],
          selectedIndex: 0,
        );

        expect(find.semantics.byLabel('List'), findsOne);
        expect(find.semantics.byLabel('Grid'), findsOne);
        handle.dispose();
      });
    });
  }
}

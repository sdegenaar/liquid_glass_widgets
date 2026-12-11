import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/widgets/interactive/scrollable_segment_content.dart';
import 'package:liquid_glass_widgets/src/widgets/interactive/segmented_control_internal.dart';

import '../../shared/test_helpers.dart';

// The test font draws every glyph one em wide, so a label's width is its
// length × font size: the selected style below is wider than the unselected
// one, as a bold selected label is on a real font.
const double _selectedSize = 20;
const double _unselectedSize = 14;
const double _padding = 12;

Widget _strip({required List<String> labels, required int selectedIndex}) {
  return createTestApp(
    child: Center(
      child: SizedBox(
        width: 320,
        child: GlassSegmentedControl.scrollable(
          segments: [for (final l in labels) GlassSegment(label: l, id: l)],
          selectedIndex: selectedIndex,
          onSegmentSelected: (_) {},
          quality: GlassQuality.premium,
          labelPadding: const EdgeInsets.symmetric(horizontal: _padding),
          selectedTextStyle: const TextStyle(fontSize: _selectedSize),
          unselectedTextStyle: const TextStyle(fontSize: _unselectedSize),
        ),
      ),
    ),
  );
}

/// The resting pill's width.
double _pillWidth(WidgetTester tester) => tester
    .widgetList<AnimatedGlassIndicator>(find.byType(AnimatedGlassIndicator))
    .first
    .exactWidth!;

/// Every painted copy of [label] drawn in the selected style.
Iterable<RenderParagraph> _selectedCopies(WidgetTester tester, String label) =>
    tester
        .renderObjectList<RenderParagraph>(find.text(label))
        .where((p) => p.text.style?.fontSize == _selectedSize);

void main() {
  for (final lens in [true, false]) {
    group('scrollable pill fits the selected label (native lens: $lens)', () {
      setUp(() => SegmentedControlContent.debugNativeLensSupported = lens);
      tearDown(() => SegmentedControlContent.debugNativeLensSupported = null);

      testWidgets('after a re-grid', (tester) async {
        await tester.pumpWidget(
          _strip(labels: const ['1h', '2h', '3h', '4h'], selectedIndex: 2),
        );
        await tester.pumpAndSettle();
        // A new list remeasures every segment once the pill is up.
        await tester.pumpWidget(_strip(
          labels: const ['1h', '2h', '2h 30m', '3h', '4h'],
          selectedIndex: 3,
        ));
        await tester.pumpAndSettle();

        expect(_pillWidth(tester), 2 * _selectedSize + 2 * _padding);
        expect(_selectedCopies(tester, '3h'), isNotEmpty);
        for (final p in _selectedCopies(tester, '3h')) {
          expect(p.didExceedMaxLines, isFalse);
        }
      });

      testWidgets('after the selection moves', (tester) async {
        await tester.pumpWidget(
          _strip(labels: const ['Mon', 'Tue', 'Wed', 'Thu'], selectedIndex: 0),
        );
        await tester.pumpAndSettle();
        await tester.pumpWidget(
          _strip(labels: const ['Mon', 'Tue', 'Wed', 'Thu'], selectedIndex: 2),
        );
        await tester.pumpAndSettle();

        expect(_pillWidth(tester), 3 * _selectedSize + 2 * _padding);
        for (final p in _selectedCopies(tester, 'Wed')) {
          expect(p.didExceedMaxLines, isFalse);
        }
        // Hidden sizers are stateless and must not duplicate TabBarItem nodes.
        expect(find.byType(TabBarItem, skipOffstage: false), findsNWidgets(4));
      });
    });
  }

  testWidgets('skips hidden sizers when styles differ only in color',
      (tester) async {
    await tester.pumpWidget(
      createTestApp(
        child: Center(
          child: SizedBox(
            width: 320,
            child: GlassSegmentedControl.scrollable(
              segments: const [
                GlassSegment(label: 'One', id: '1'),
                GlassSegment(label: 'Two', id: '2'),
              ],
              selectedIndex: 0,
              onSegmentSelected: (_) {},
              quality: GlassQuality.premium,
              selectedTextStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Color(0xFFFFFFFF),
              ),
              unselectedTextStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Color(0xFF888888),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(IndexedStack, skipOffstage: false), findsNothing);
    expect(find.byType(TabBarItem, skipOffstage: false), findsNWidgets(2));
  });
}

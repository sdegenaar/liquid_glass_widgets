// Leak & lifecycle regression tests for Batch 4A: Interactive Controls,
// Indicators & Setup.
//
// Exercises GlassSegmentedControl / SegmentedControlContent (I1),
// GlassPalettePicker (I2), ScrollableSegmentContent (I3–I6),
// GlassSegmentedControl scrollController swaps (I7), GlassButton (I8),
// GlassSlider (I9), GlassColorWell (I10), LensContentWarp (I11), and clean
// interactive controls under strict LeakTesting (zero ignored classes).

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/widgets/surfaces/lens_content_warp.dart';
import 'package:liquid_glass_widgets/widgets/shared/glass_effect.dart';

final _strictLeaks =
    LeakTesting.settings.withTrackedAll().withTracked(allNotDisposed: true);

void main() {
  setUpAll(() {
    expect(LightweightLiquidGlass.dummyImage, isNotNull);
    expect(GlassEffect.dummyImage, isNotNull);
  });

  group('I1: Fixed GlassSegmentedControl dynamic length changes', () {
    testWidgets(
      'growing and shrinking segments leaks zero ValueNotifiers and never crashes',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        Widget buildControl(List<String> labels, int selected) {
          return CupertinoApp(
            home: Center(
              child: SizedBox(
                width: 300,
                child: GlassSegmentedControl(
                  segments: [
                    for (final label in labels) GlassSegment(label: label),
                  ],
                  selectedIndex: selected,
                  onSegmentSelected: (_) {},
                ),
              ),
            ),
          );
        }

        await tester.pumpWidget(buildControl(['A', 'B', 'C', 'D'], 1));
        await tester.pump();

        // Shrink 4 -> 2 (previously disposed _focusNotifiers synchronously
        // before child GlassFocusRegions unmounted -> use-after-dispose crash!).
        await tester.pumpWidget(buildControl(['A', 'B'], 0));
        await tester.pump();
        expect(tester.takeException(), isNull);

        // Grow 2 -> 5 and shrink again.
        await tester.pumpWidget(buildControl(['A', 'B', 'C', 'D', 'E'], 3));
        await tester.pump();
        await tester.pumpWidget(buildControl(['A', 'B'], 1));
        await tester.pump();
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  });

  group('I2: GlassPalettePicker dynamic resize & mid-press disable', () {
    testWidgets(
      'shrinking options defers FocusNode disposal safely and disables mid-press',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        final allOptions = const [
          GlassPaletteOption<int>.color(
            value: 0,
            color: CupertinoColors.systemRed,
            semanticLabel: 'Red',
          ),
          GlassPaletteOption<int>.color(
            value: 1,
            color: CupertinoColors.systemGreen,
            semanticLabel: 'Green',
          ),
          GlassPaletteOption<int>.color(
            value: 2,
            color: CupertinoColors.systemBlue,
            semanticLabel: 'Blue',
          ),
          GlassPaletteOption<int>.color(
            value: 3,
            color: CupertinoColors.systemOrange,
            semanticLabel: 'Orange',
          ),
        ];

        Widget buildPicker({
          required List<GlassPaletteOption<int>> options,
          required ValueChanged<int>? onChanged,
        }) {
          return CupertinoApp(
            home: Center(
              child: GlassPalettePicker<int>(
                style: GlassPaletteStyle.palette,
                options: options,
                value: 0,
                onChanged: onChanged,
              ),
            ),
          );
        }

        await tester.pumpWidget(
          buildPicker(options: allOptions, onChanged: (_) {}),
        );
        await tester.pump();

        // Press down on last option, then shrink options & disable mid-press.
        final gesture = await tester.startGesture(
          tester.getCenter(find.bySemanticsLabel('Orange')),
        );
        await tester.pump();

        // Shrink 4 -> 2 (previously synchronously disposed FocusNodes[2..3]!).
        await tester.pumpWidget(
          buildPicker(options: allOptions.sublist(0, 2), onChanged: null),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        await gesture.up();
        await tester.pump();

        // Shrink again and immediately unmount on the same frame (drains pending).
        await tester.pumpWidget(
          buildPicker(options: allOptions, onChanged: (_) {}),
        );
        await tester.pump();
        await tester.pumpWidget(
          buildPicker(options: allOptions.sublist(0, 1), onChanged: (_) {}),
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  });

  group('I3–I7: Scrollable GlassSegmentedControl & ScrollableSegmentContent',
      () {
    testWidgets(
      'scrollController swaps (null <-> ext, A -> B), isScrollable toggles, '
      'center-alignment unmount mid-delay, and dynamic ID churn leak nothing',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        final ctrlA = ScrollController();
        final ctrlB = ScrollController();
        addTearDown(() {
          ctrlA.dispose();
          ctrlB.dispose();
        });

        List<GlassSegment> makeSegments(int prefix, int count) => List.generate(
              count,
              (i) => GlassSegment(
                id: 'seg-$prefix-$i',
                label: 'Item $prefix-$i',
              ),
            );

        Widget buildControl({
          required bool isScrollable,
          required ScrollController? controller,
          required List<GlassSegment> segments,
          required int selected,
          bool enabled = true,
        }) {
          return CupertinoApp(
            home: Center(
              child: SizedBox(
                width: 240,
                child: isScrollable
                    ? GlassSegmentedControl.scrollable(
                        segments: segments,
                        selectedIndex: selected,
                        onSegmentSelected: (_) {},
                        scrollController: controller,
                        selectionAlignment: SegmentSelectionAlignment.center,
                        regridDuration: const Duration(milliseconds: 200),
                        enabled: enabled,
                      )
                    : GlassSegmentedControl(
                        segments: segments,
                        selectedIndex: selected,
                        onSegmentSelected: (_) {},
                        enabled: enabled,
                      ),
              ),
            ),
          );
        }

        // Fixed mode: must not allocate unused ScrollController.
        await tester.pumpWidget(
          buildControl(
            isScrollable: false,
            controller: null,
            segments: makeSegments(0, 3),
            selected: 0,
          ),
        );
        await tester.pump();

        // Toggle isScrollable: false -> true with owned controller.
        await tester.pumpWidget(
          buildControl(
            isScrollable: true,
            controller: null,
            segments: makeSegments(1, 8),
            selected: 0,
          ),
        );
        await tester.pump();

        // Swap null -> ctrlA (retires owned controller post-frame).
        await tester.pumpWidget(
          buildControl(
            isScrollable: true,
            controller: ctrlA,
            segments: makeSegments(1, 8),
            selected: 4,
          ),
        );
        await tester.pump();

        // Swap ctrlA -> ctrlB and churn segment IDs (prunes _cellKeysById).
        await tester.pumpWidget(
          buildControl(
            isScrollable: true,
            controller: ctrlB,
            segments: makeSegments(2, 6),
            selected: 2,
          ),
        );
        await tester.pump();

        // Start a re-grid morph (preserving selected segment identity) and
        // immediately toggle isScrollable true -> false mid-morph -> must
        // abort morph & dispose _morphCtrl/_morphAnim cleanly!
        await tester.pumpWidget(
          buildControl(
            isScrollable: true,
            controller: ctrlB,
            segments: makeSegments(2, 4),
            selected: 2,
          ),
        );
        await tester.pump(const Duration(milliseconds: 32));
        await tester.pumpWidget(
          buildControl(
            isScrollable: false,
            controller: null,
            segments: makeSegments(2, 4),
            selected: 2,
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        // Re-enter scrollable mode, trigger center-alignment _seatSelection
        // delay, disable mid-delay (cancels timer), then trigger again and
        // unmount BEFORE the 150ms timer fires (I3: zero pending timers!).
        await tester.pumpWidget(
          buildControl(
            isScrollable: true,
            controller: ctrlB,
            segments: makeSegments(2, 6),
            selected: 1,
          ),
        );
        await tester.pump();
        await tester.pumpWidget(
          buildControl(
            isScrollable: true,
            controller: ctrlB,
            segments: makeSegments(2, 6),
            selected: 4,
          ),
        );
        await tester.pump();
        await tester.pumpWidget(
          buildControl(
            isScrollable: true,
            controller: ctrlB,
            segments: makeSegments(2, 6),
            selected: 4,
            enabled: false,
          ),
        );
        await tester.pump(const Duration(milliseconds: 180));
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          buildControl(
            isScrollable: true,
            controller: ctrlB,
            segments: makeSegments(2, 6),
            selected: 5,
            enabled: true,
          ),
        );
        await tester.pump();
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();

        // External controllers must still be alive & undisposed.
        expect(ctrlA.hasClients, isFalse);
        expect(ctrlB.hasClients, isFalse);
      },
    );
  });

  group('I8: GlassButton keyboard timer & mid-press disable', () {
    testWidgets(
      'keyboard activation that immediately unmounts leaves zero pending timers '
      'and disabling mid-press reverses cleanly',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        var mountedButton = true;
        var enabled = true;
        late StateSetter setHostState;
        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);

        await tester.pumpWidget(
          CupertinoApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                if (!mountedButton) return const SizedBox.shrink();
                return Center(
                  child: GlassButton(
                    icon: const Icon(CupertinoIcons.add),
                    focusNode: focusNode,
                    enabled: enabled,
                    onTap: () => setState(() => mountedButton = false),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pump();

        // Focus & press down, then disable mid-press (must reverse saturation).
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(GlassButton)),
        );
        await tester.pump(const Duration(milliseconds: 30));
        setHostState(() => enabled = false);
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();

        // Re-enable, focus, and activate via Enter -> unmounts immediately!
        setHostState(() => enabled = true);
        await tester.pump();
        focusNode.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(mountedButton, isFalse);
        expect(find.byType(GlassButton), findsNothing);

        // No pending 150ms Future.delayed timer may remain after unmount.
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  });

  group('I9: GlassSlider mid-drag disable & zero-width NaN guard', () {
    testWidgets(
      'disabling mid-drag resets lifted state and zero-width drag never spins Ticker',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        double value = 0.5;
        void onChanged(double v) => value = v;

        Widget buildSlider({
          required double width,
          required ValueChanged<double>? handler,
        }) {
          return CupertinoApp(
            home: Center(
              child: SizedBox(
                width: width,
                child: GlassSlider(
                  value: value,
                  onChanged: handler,
                ),
              ),
            ),
          );
        }

        // Start drag, then disable mid-drag (onChanged -> null).
        await tester.pumpWidget(buildSlider(width: 240, handler: onChanged));
        await tester.pump();
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(GlassSlider)),
        );
        await gesture.moveBy(const Offset(30, 0));
        await tester.pump(const Duration(milliseconds: 32));

        await tester.pumpWidget(buildSlider(width: 240, handler: null));
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();

        // Narrow/zero-track-width drag must NOT feed NaN into _jellyController.
        await tester.pumpWidget(buildSlider(width: 20, handler: onChanged));
        await tester.pump();
        final narrowGesture = await tester.startGesture(
          tester.getCenter(find.byType(GlassSlider)),
        );
        await narrowGesture.moveBy(const Offset(10, 0));
        await tester.pump(const Duration(milliseconds: 16));
        await narrowGesture.up();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  });

  group('I10, I11 & clean interactive controls', () {
    testWidgets(
      'GlassColorWell mid-press disable, LensContentWarp reset, and clean '
      'interactive controls dispose cleanly',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        var wellEnabled = true;
        late StateSetter setWellState;

        await tester.pumpWidget(
          CupertinoApp(
            home: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                StatefulBuilder(
                  builder: (context, setState) {
                    setWellState = setState;
                    return GlassColorWell(
                      color: CupertinoColors.systemBlue,
                      enabled: wellEnabled,
                      onPressed: () {},
                    );
                  },
                ),
                GlassSwitch(value: true, onChanged: (_) {}),
                GlassToggle.button(
                  label: 'Bold',
                  value: true,
                  onChanged: (_) {},
                ),
                GlassPageControl(
                    count: 4, currentPage: 1, onPageChanged: (_) {}),
                const GlassProgressIndicator.circular(),
              ],
            ),
          ),
        );
        await tester.pump();

        // Press GlassColorWell then disable mid-press (I10).
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(GlassColorWell)),
        );
        await tester.pump();
        setWellState(() => wellEnabled = false);
        await tester.pump();
        await gesture.up();
        await tester.pump();

        // I11: LensContentWarp preWarm + resetForTesting.
        await tester.runAsync(LensContentWarp.preWarm);
        LensContentWarp.resetForTesting();
        expect(LensContentWarp.isReady, isFalse);

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  });
}

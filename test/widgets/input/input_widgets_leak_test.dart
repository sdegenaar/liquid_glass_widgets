// Leak & lifecycle regression tests for Batch 4B: Input Widgets & ActionSheet.
//
// Exercises GlassSearchBar (N1), GlassDatePicker.compact & popovers (N2, N3),
// showGlassActionSheet ios27 & classic paths (N4), and clean input widgets
// (GlassTextField, GlassPasswordField, GlassTextArea, GlassPicker,
// GlassFormField) under strict LeakTesting (zero ignored classes).

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/widgets/shared/glass_effect.dart';

final _strictLeaks =
    LeakTesting.settings.withTrackedAll().withTracked(allNotDisposed: true);

void main() {
  setUpAll(() {
    expect(LightweightLiquidGlass.dummyImage, isNotNull);
    expect(GlassEffect.dummyImage, isNotNull);
  });

  group('N1: GlassSearchBar controller & focusNode swaps', () {
    testWidgets(
      'full swap matrix (null -> A -> B -> null) detaches listeners, disposes '
      'owned instances cleanly, and allows caller to dispose A safely',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        final ctrlA = TextEditingController(text: 'hello');
        final ctrlB = TextEditingController(text: 'world');
        final nodeA = FocusNode();
        final nodeB = FocusNode();
        addTearDown(() {
          ctrlB.dispose();
          nodeB.dispose();
        });

        Widget buildBar({
          TextEditingController? controller,
          FocusNode? focusNode,
        }) {
          return CupertinoApp(
            home: Center(
              child: SizedBox(
                width: 300,
                child: GlassSearchBar(
                  controller: controller,
                  focusNode: focusNode,
                  showsCancelButton: true,
                ),
              ),
            ),
          );
        }

        // 1. Start with internal owned controller & focusNode.
        await tester.pumpWidget(buildBar());
        await tester.pump();

        // 2. Swap null -> A (must retire internal controller/node post-frame).
        await tester.pumpWidget(buildBar(controller: ctrlA, focusNode: nodeA));
        await tester.pump();
        expect(find.text('hello'), findsOneWidget);

        // 3. Swap A -> B, then IMMEDIATELY dispose A (caller-owned!).
        await tester.pumpWidget(buildBar(controller: ctrlB, focusNode: nodeB));
        await tester.pump();
        ctrlA.dispose();
        nodeA.dispose();
        expect(find.text('world'), findsOneWidget);

        // Interact with B to verify zero dangling references to disposed A.
        ctrlB.text = 'updated';
        nodeB.requestFocus();
        await tester.pump();
        expect(tester.takeException(), isNull);

        // 4. Swap B -> null (allocates owned controller/node, never disposes B).
        await tester.pumpWidget(buildBar());
        await tester.pump();

        // 5. Unmount cleanly.
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();

        // B must still be usable (not disposed by GlassSearchBar).
        expect(() => ctrlB.text = 'alive', returnsNormally);
        expect(() => nodeB.canRequestFocus = true, returnsNormally);
      },
    );
  });

  group('N2 & N3: GlassDatePicker.compact popover lifecycle', () {
    testWidgets(
      'calendar & time popovers toggle, survive parent unmount while open, and '
      'dispose PageControllers with zero leaks',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        var showPicker = true;
        late StateSetter setHostState;
        final initial = DateTime(2026, 6, 15, 10, 30);

        await tester.pumpWidget(
          CupertinoApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return Center(
                  child: showPicker
                      ? GlassDatePicker.compact(
                          initialDateTime: initial,
                          mode: GlassDatePickerMode.dateAndTime,
                          onDateTimeChanged: (_) {},
                        )
                      : const SizedBox.shrink(),
                );
              },
            ),
          ),
        );
        await tester.pump();

        // Open calendar popover by tapping the date pill ("Jun 15, 2026").
        await tester.tap(find.text('Jun 15, 2026'));
        await tester.pumpAndSettle();
        expect(find.text('June 2026'), findsOneWidget);

        // Toggle month/year wheel open & closed twice (tests N2 hasClients).
        await tester.tap(find.text('June 2026'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('June 2026'));
        await tester.pumpAndSettle();

        // Unmount parent GlassDatePicker.compact WHILE popover is still open!
        setHostState(() => showPicker = false);
        await tester.pump();

        // Interact with the still-open popover: toggle header & tap a day
        // (N3: must NOT crash with setState after dispose or double-dispose
        // _monthPageController!).
        await tester.tap(find.text('June 2026'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('June 2026'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('20'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Dismiss the popover barrier.
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        // Re-mount picker and open + dismiss the time popover (must not leak
        // any unused calendar PageController!).
        setHostState(() => showPicker = true);
        await tester.pump();
        await tester.tap(find.text('10:30 AM'));
        await tester.pumpAndSettle();
        expect(find.byType(CupertinoDatePicker), findsOneWidget);

        // Unmount parent while time popover is open, then dismiss.
        setHostState(() => showPicker = false);
        await tester.pump();
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  });

  group('N4: showGlassActionSheet double-pop & deactivated-context guards', () {
    for (final style in [GlassStyle.ios27, GlassStyle.classic]) {
      testWidgets(
        'action callback manually popping route does not double-pop ($style)',
        experimentalLeakTesting: _strictLeaks,
        (tester) async {
          var underlyingPopped = false;

          await tester.pumpWidget(
            CupertinoApp(
              theme: const CupertinoThemeData(),
              home: GlassTheme(
                data: GlassThemeData(style: style),
                child: Builder(
                  builder: (rootCtx) => CupertinoButton(
                    onPressed: () {
                      Navigator.of(rootCtx).push<void>(
                        CupertinoPageRoute<void>(
                          builder: (pageCtx) => PopScope(
                            onPopInvokedWithResult: (didPop, _) {
                              if (didPop) underlyingPopped = true;
                            },
                            child: CupertinoButton(
                              onPressed: () {
                                showGlassActionSheet<void>(
                                  context: pageCtx,
                                  title: 'Confirm',
                                  actions: [
                                    GlassActionSheetAction(
                                      label: 'Self-Pop Action',
                                      onPressed: () {
                                        // Caller manually pops the sheet route.
                                        Navigator.of(pageCtx).pop();
                                      },
                                    ),
                                  ],
                                );
                              },
                              child: const Text('Open Sheet'),
                            ),
                          ),
                        ),
                      );
                    },
                    child: const Text('Go To Page'),
                  ),
                ),
              ),
            ),
          );

          await tester.tap(find.text('Go To Page'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Open Sheet'));
          await tester.pumpAndSettle();
          expect(find.text('Self-Pop Action'), findsOneWidget);

          // Tap action whose callback already pops the sheet route.
          await tester.tap(find.text('Self-Pop Action'));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(
            underlyingPopped,
            isFalse,
            reason: 'Underlying route must NOT be double-popped',
          );
          expect(find.text('Open Sheet'), findsOneWidget);

          await tester.pumpWidget(const SizedBox());
          await tester.pumpAndSettle();
        },
      );
    }
  });

  group('GlassTextField focusNode & controller swaps', () {
    testWidgets(
      'swapping focusNode (null -> A -> B -> null) defers owned node disposal '
      'safely without crashing child GlassFocusRegion / CupertinoTextField',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        final ctrlA = TextEditingController(text: 'alpha');
        final ctrlB = TextEditingController(text: 'beta');
        final nodeA = FocusNode();
        final nodeB = FocusNode();
        addTearDown(() {
          ctrlB.dispose();
          nodeB.dispose();
        });

        Widget buildField({
          TextEditingController? controller,
          FocusNode? focusNode,
          bool enabled = true,
        }) {
          return CupertinoApp(
            home: Center(
              child: SizedBox(
                width: 260,
                child: GlassTextField(
                  controller: controller,
                  focusNode: focusNode,
                  enabled: enabled,
                  placeholder: 'Type here',
                  onLineCountChanged: (_) {},
                ),
              ),
            ),
          );
        }

        // 1. Start with internal owned FocusNode.
        await tester.pumpWidget(buildField());
        await tester.pump();

        // 2. Swap null -> nodeA (previously crashed synchronously when
        // GlassFocusRegion.observe & CupertinoTextField detached from the
        // already-disposed internal FocusNode!).
        await tester
            .pumpWidget(buildField(controller: ctrlA, focusNode: nodeA));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('alpha'), findsOneWidget);

        // 3. Swap A -> B and immediately dispose caller-owned A.
        await tester
            .pumpWidget(buildField(controller: ctrlB, focusNode: nodeB));
        await tester.pump();
        ctrlA.dispose();
        nodeA.dispose();
        nodeB.requestFocus();
        await tester.pump();
        expect(tester.takeException(), isNull);

        // 4. Swap B -> null (allocates internal node), then immediately swap
        // back to B and unmount same frame to exercise pending drain in dispose.
        await tester.pumpWidget(buildField(controller: ctrlB, focusNode: null));
        await tester.pump();
        await tester.pumpWidget(
          buildField(controller: ctrlB, focusNode: nodeB, enabled: false),
        );
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();

        // Caller-owned B must still be usable.
        expect(() => ctrlB.text = 'still alive', returnsNormally);
        expect(() => nodeB.canRequestFocus = true, returnsNormally);
      },
    );
  });

  group('GlassPicker.showSheet double-pop guard', () {
    testWidgets(
      'rapid double-tap on Done does not pop underlying route and leaks nothing',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        var underlyingPopped = false;
        String? picked;

        await tester.pumpWidget(
          CupertinoApp(
            home: Builder(
              builder: (rootCtx) => CupertinoButton(
                onPressed: () {
                  Navigator.of(rootCtx).push<void>(
                    CupertinoPageRoute<void>(
                      builder: (pageCtx) => PopScope(
                        onPopInvokedWithResult: (didPop, _) {
                          if (didPop) underlyingPopped = true;
                        },
                        child: CupertinoButton(
                          onPressed: () async {
                            picked = await GlassPicker.showSheet<String>(
                              context: pageCtx,
                              title: 'Pick Fruit',
                              items: const ['Apple', 'Banana'],
                              itemBuilder: (item) => Center(child: Text(item)),
                            );
                          },
                          child: const Text('Open Picker'),
                        ),
                      ),
                    ),
                  );
                },
                child: const Text('Go To Picker Page'),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Go To Picker Page'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Open Picker'));
        await tester.pumpAndSettle();
        expect(find.text('Done'), findsOneWidget);

        // Rapid double-tap Done during dismiss transition.
        await tester.tap(find.text('Done'));
        await tester.pump(const Duration(milliseconds: 16));
        await tester.tap(find.text('Done'), warnIfMissed: false);
        await tester.pumpAndSettle();

        expect(picked, 'Apple');
        expect(underlyingPopped, isFalse);
        expect(find.text('Open Picker'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  });

  group('Clean Batch 4B input widgets', () {
    testWidgets(
      'GlassTextField, GlassPasswordField, GlassTextArea, GlassFormField, '
      'and GlassPicker dispose cleanly',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        final ctrl = TextEditingController(text: 'abc');
        final node = FocusNode();
        addTearDown(() {
          ctrl.dispose();
          node.dispose();
        });

        await tester.pumpWidget(
          CupertinoApp(
            home: SingleChildScrollView(
              child: Column(
                children: [
                  GlassFormField(
                    label: 'Name',
                    child: GlassTextField(
                      controller: ctrl,
                      focusNode: node,
                      placeholder: 'Enter name',
                    ),
                  ),
                  const GlassPasswordField(placeholder: 'Password'),
                  const GlassTextArea(placeholder: 'Notes'),
                  GlassPicker(
                    value: 'One',
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        // Focus field and unmount cleanly.
        node.requestFocus();
        await tester.pump();
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  });
}

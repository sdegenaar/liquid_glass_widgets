// Leak & lifecycle regression tests for Batch 4C: Containers, Lists & Helpers.
//
// Exercises GlassSwipeActions (C1–C3), GlassStepper (C4),
// GlassDisclosureGroup (C5), GlassListTile (C6, C7), GlassMorphTrigger /
// GlassMorphAnchor (C8), GlassReorderableList (C9), and clean containers
// (SliverGlassGroupedSection, GlassToolbar, GlassGroupedSection) under strict
// LeakTesting (zero ignored classes).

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

  group(
      'C1–C3: GlassSwipeActions CurvedAnimation, scope swap & mid-drag safety',
      () {
    testWidgets(
      'drag frames with onDismissed leak zero CurvedAnimations, disabling '
      'mid-drag notifies safely without build-phase setState crash, and '
      'emptying actions mid-drag does not throw StateError',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        final controller = GlassSwipeController();
        addTearDown(controller.dispose);
        final states = <GlassSwipeState>[];
        var enabled = true;
        var hasTrailing = true;
        late StateSetter setHostState;

        await tester.pumpWidget(
          CupertinoApp(
            home: GlassSwipeActionScope(
              child: StatefulBuilder(
                builder: (context, setState) {
                  setHostState = setState;
                  return ListView(
                    children: [
                      GlassSwipeActions(
                        controller: controller,
                        enabled: enabled,
                        onSwipeStateChanged: (s) {
                          // Parent setState inside onSwipeStateChanged must be
                          // safe even when triggered by didUpdateWidget!
                          setState(() => states.add(s));
                        },
                        onDismissed: () {},
                        leadingActions: [
                          GlassSwipeAction(
                            icon: const Icon(CupertinoIcons.pin),
                            label: const Text('Pin'),
                            onTap: () {},
                          ),
                        ],
                        trailingActions: hasTrailing
                            ? [
                                GlassSwipeAction(
                                  icon: const Icon(CupertinoIcons.trash),
                                  label: const Text('Delete'),
                                  isDestructive: true,
                                  onTap: () {},
                                ),
                              ]
                            : const [],
                        child: const SizedBox(
                          height: 64,
                          child: Center(child: Text('Swipeable Row')),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
        await tester.pump();

        // Drag through multiple frames (C1: previously leaked a CurvedAnimation
        // on EVERY rebuild!).
        final center = tester.getCenter(find.text('Swipeable Row'));
        final drag1 = await tester.startGesture(center);
        for (var i = 0; i < 6; i++) {
          await drag1.moveBy(const Offset(-25, 0));
          await tester.pump(const Duration(milliseconds: 16));
        }

        // Empty trailing actions mid-drag while leading actions remain, then
        // lift finger (C3: must not throw StateError: No element!).
        setHostState(() => hasTrailing = false);
        await tester.pump();
        await drag1.up();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Restore trailing actions, drag open, then disable mid-drag (C3).
        setHostState(() => hasTrailing = true);
        await tester.pump();
        final drag2 = await tester.startGesture(center);
        await drag2.moveBy(const Offset(-120, 0));
        await tester.pump(const Duration(milliseconds: 16));
        setHostState(() => enabled = false);
        await tester.pump();
        await drag2.up();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(states, isNotEmpty);

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'reparenting open GlassSwipeActions across scopes unregisters old scope',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        final rowKey = GlobalKey<GlassSwipeActionsState>();
        final scopeAKey = GlobalKey<GlassSwipeActionScopeState>();
        final scopeBKey = GlobalKey<GlassSwipeActionScopeState>();
        var inScopeA = true;
        late StateSetter setHostState;

        Widget buildRow() => GlassSwipeActions(
              key: rowKey,
              onDismissed: () {},
              trailingActions: [
                GlassSwipeAction(
                  icon: const Icon(CupertinoIcons.trash),
                  label: const Text('Delete'),
                  isDestructive: true,
                  onTap: () {},
                ),
              ],
              child: const SizedBox(
                height: 60,
                child: Center(child: Text('Movable')),
              ),
            );

        await tester.pumpWidget(
          CupertinoApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return Column(
                  children: [
                    GlassSwipeActionScope(
                      key: scopeAKey,
                      child: inScopeA ? buildRow() : const SizedBox(height: 60),
                    ),
                    GlassSwipeActionScope(
                      key: scopeBKey,
                      child: inScopeA ? const SizedBox(height: 60) : buildRow(),
                    ),
                  ],
                );
              },
            ),
          ),
        );
        await tester.pump();

        // Open row while inside scope A, then move it to scope B (C2).
        rowKey.currentState!.openTrailing(animated: false);
        await tester.pump();
        expect(rowKey.currentState!.isOpen, isTrue);

        setHostState(() => inScopeA = false);
        await tester.pump();

        // Closing scope A must not affect the row now owned by scope B,
        // and closing scope B closes it cleanly.
        scopeAKey.currentState!.closeOpenRow();
        await tester.pump();
        expect(rowKey.currentState!.isOpen, isTrue);

        scopeBKey.currentState!.closeOpenRow();
        await tester.pumpAndSettle();
        expect(rowKey.currentState!.isOpen, isFalse);

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  });

  group('C4: GlassStepper multi-touch repeat timer & disable safety', () {
    testWidgets(
      'overlapping multi-touch hold and unmount/disable leave zero pending timers',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        double value = 5.0;
        void handler(double v) => value = v;

        Widget buildStepper(ValueChanged<double>? onChanged) {
          return CupertinoApp(
            home: Center(
              child: GlassStepper(
                value: value,
                min: 0,
                max: 10,
                step: 1,
                autoRepeatDelay: const Duration(milliseconds: 50),
                autoRepeatInterval: const Duration(milliseconds: 25),
                onChanged: onChanged,
              ),
            ),
          );
        }

        await tester.pumpWidget(buildStepper(handler));
        await tester.pump();

        // Press Decrement, then ALSO press Increment (overlapping multi-touch!
        // Previously overwrote _delayTimer leaving an infinite Timer.periodic!).
        final decGesture = await tester.startGesture(
          tester.getCenter(find.bySemanticsLabel('Decrement')),
        );
        await tester.pump(const Duration(milliseconds: 20));
        final incGesture = await tester.startGesture(
          tester.getCenter(find.bySemanticsLabel('Increment')),
        );
        await tester.pump(const Duration(milliseconds: 80));

        // Disable mid-hold -> must cancel active repeat timer immediately.
        await tester.pumpWidget(buildStepper(null));
        await tester.pump(const Duration(milliseconds: 60));
        await decGesture.up();
        await incGesture.up();

        // Hold '+' right up to max boundary (wraps: false) -> timer must
        // self-cancel cleanly as soon as max is reached, with zero lingering
        // periodic timer while finger remains down.
        value = 9.0;
        late StateSetter setBoundState;
        await tester.pumpWidget(
          CupertinoApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                setBoundState = setState;
                return Center(
                  child: GlassStepper(
                    value: value,
                    min: 0,
                    max: 10,
                    step: 1,
                    autoRepeatDelay: const Duration(milliseconds: 50),
                    autoRepeatInterval: const Duration(milliseconds: 25),
                    onChanged: (v) => setBoundState(() => value = v),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pump();
        final boundaryHold = await tester.startGesture(
          tester.getCenter(find.bySemanticsLabel('Increment')),
        );
        await tester.pump(const Duration(milliseconds: 150));
        expect(value, 10.0);
        await boundaryHold.up();
        await tester.pumpAndSettle();

        // Re-enable, hold again, and UNMOUNT mid-repeat -> zero pending timers!
        value = 5.0;
        await tester.pumpWidget(buildStepper(handler));
        await tester.pump();
        final holdGesture = await tester.startGesture(
          tester.getCenter(find.bySemanticsLabel('Increment')),
        );
        await tester.pump(const Duration(milliseconds: 20));
        await tester.pumpWidget(const SizedBox());
        await holdGesture.cancel();
        await tester.pumpAndSettle();
      },
    );
  });

  group('C5: GlassDisclosureGroup CurvedAnimation & spring transitions', () {
    testWidgets(
      'swapping curve/spring/duration and interrupting spring leaks zero CurvedAnimations',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        Widget buildGroup({
          required bool expanded,
          SpringDescription? spring,
          Curve curve = Curves.easeInOut,
          Duration duration = const Duration(milliseconds: 200),
        }) {
          return CupertinoApp(
            home: Center(
              child: GlassDisclosureGroup(
                title: const Text('Details'),
                isExpanded: expanded,
                spring: spring,
                animationCurve: curve,
                animationDuration: duration,
                children: const [SizedBox(height: 80, child: Text('Body'))],
              ),
            ),
          );
        }

        await tester.pumpWidget(buildGroup(expanded: false));
        await tester.pump();

        // Swap curve and duration (previously leaked previous CurvedAnimation).
        await tester.pumpWidget(
          buildGroup(
            expanded: true,
            curve: Curves.easeOutCubic,
            duration: const Duration(milliseconds: 120),
          ),
        );
        await tester.pump(const Duration(milliseconds: 40));

        // Switch to spring while expanding, then immediately collapse without
        // spring before the first spring tick completes.
        await tester.pumpWidget(
          buildGroup(expanded: true, spring: GlassSpring.snappy()),
        );
        await tester.pumpWidget(buildGroup(expanded: false, spring: null));
        await tester.pumpAndSettle();

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  });

  group('C6 & C7: GlassListTile edit confirmation, CurvedAnimation & delete',
      () {
    testWidgets(
      'exiting ambient GlassEditScope during delete confirmation never throws '
      'setState-in-build, double-tap Delete fires once, and zero animations leak',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        final editController = GlassEditController(
          initialMode: GlassEditMode.active,
        );
        addTearDown(editController.dispose);
        var deleteCount = 0;

        await tester.pumpWidget(
          CupertinoApp(
            home: GlassEditScope(
              controller: editController,
              child: ListView(
                children: [
                  GlassListTile(
                    title: const Text('Row 1'),
                    onDelete: () => deleteCount++,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Open delete confirmation (creates lazy _confirmController +
        // _confirmAnimation CurvedAnimation).
        await tester.tap(find.byIcon(CupertinoIcons.minus_circle_fill));
        await tester.pumpAndSettle();
        expect(find.text('Delete'), findsOneWidget);

        // Exit ambient GlassEditScope while delete confirmation is open!
        // (Previously mutated _confirmController.value = 0.0 inside build(),
        // firing status listener's setState() during build!)
        editController.stopEditing();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Re-enter edit mode, open confirmation, cancel (starts reverse),
        // then exit edit mode mid-reverse -> ticker snaps cleanly with no error.
        editController.startEditing();
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(CupertinoIcons.minus_circle_fill));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Row 1'));
        await tester.pump(const Duration(milliseconds: 30));
        editController.stopEditing();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Re-enter edit mode, open confirmation, double-tap Delete -> fires once!
        editController.startEditing();
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(CupertinoIcons.minus_circle_fill));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pump(const Duration(milliseconds: 16));
        await tester.tap(find.text('Delete'), warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(deleteCount, 1);

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  });

  group('C8: GlassMorphTrigger / GlassMorphAnchor child-before-parent dispose',
      () {
    testWidgets(
      'ancestor removing presentationChanges listener after child trigger '
      'disposes does not throw used-after-disposed',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        GlassMorphAnchor? capturedAnchor;
        var listenerCalls = 0;
        void onPresentationChanged() => listenerCalls++;

        await tester.pumpWidget(
          CupertinoApp(
            home: Center(
              child: _AncestorAnchorListener(
                onAnchorReady: (anchor) {
                  capturedAnchor = anchor;
                  anchor.presentationChanges.addListener(onPresentationChanged);
                },
                onDispose: () {
                  // Runs AFTER child GlassMorphTriggerState.dispose()!
                  capturedAnchor?.presentationChanges
                      .removeListener(onPresentationChanged);
                },
                child: GlassMorphTrigger(
                  builder: (context, anchor) {
                    capturedAnchor ??= anchor;
                    return const SizedBox(width: 44, height: 44);
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(capturedAnchor, isNotNull);
        capturedAnchor!.presentationChanges.addListener(onPresentationChanged);

        // Unmount parent + child together (child disposes _AnchorNotifier first,
        // parent's dispose calls removeListener on it -> must NOT crash!).
        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(listenerCalls, 0);
      },
    );
  });

  group('C9 & clean Batch 4C containers', () {
    testWidgets(
      'GlassReorderableList.grouped mid-drag itemCount change & drag cancel '
      'plus SliverGlassGroupedSection and GlassToolbar unmount cleanly',
      experimentalLeakTesting: _strictLeaks,
      (tester) async {
        final editController = GlassEditController(
          initialMode: GlassEditMode.active,
        );
        addTearDown(editController.dispose);
        var items = ['One', 'Two', 'Three'];
        late StateSetter setHostState;

        await tester.pumpWidget(
          CupertinoApp(
            home: GlassEditScope(
              controller: editController,
              child: Column(
                children: [
                  Expanded(
                    child: StatefulBuilder(
                      builder: (context, setState) {
                        setHostState = setState;
                        return GlassReorderableList.grouped(
                          surfaceStyle: GlassSurfaceStyle.solid,
                          itemCount: items.length,
                          onReorderItem: (_, __) {},
                          itemBuilder: (context, index) => GlassListTile(
                            key: ValueKey(items[index]),
                            title: Text(items[index]),
                            canReorder: true,
                            reorderIndex: index,
                          ),
                        );
                      },
                    ),
                  ),
                  SizedBox(
                    height: 120,
                    child: CustomScrollView(
                      slivers: [
                        SliverGlassGroupedSection.builder(
                          itemCount: 3,
                          itemBuilder: (_, i) => SizedBox(
                            height: 36,
                            child: Text('Sliver $i'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  GlassToolbar(
                    children: [
                      GlassButton(
                        icon: const Icon(CupertinoIcons.share),
                        onTap: () {},
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Start a reorder drag on the first grabber, change itemCount mid-drag,
        // then cancel gesture (C9: must reset _draggedIndex & never crash).
        final grabber = find.bySubtype<ReorderableDragStartListener>().first;
        final drag = await tester.startGesture(tester.getCenter(grabber));
        await tester.pump(const Duration(milliseconds: 50));
        await drag.moveBy(const Offset(0, 40));
        await tester.pump(const Duration(milliseconds: 50));

        setHostState(() => items = ['One', 'Two']);
        await tester.pump();
        await drag.cancel();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pumpAndSettle();
      },
    );
  });
}

class _AncestorAnchorListener extends StatefulWidget {
  const _AncestorAnchorListener({
    required this.onAnchorReady,
    required this.onDispose,
    required this.child,
  });

  final ValueChanged<GlassMorphAnchor> onAnchorReady;
  final VoidCallback onDispose;
  final Widget child;

  @override
  State<_AncestorAnchorListener> createState() =>
      _AncestorAnchorListenerState();
}

class _AncestorAnchorListenerState extends State<_AncestorAnchorListener> {
  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

// Full-stack composition and lifecycle stress test.
//
// Exercises the cross-batch widget pairs together in one realistic app tree
// under global strict LeakTesting:
//   - GlassNavigationShell + GlassAppBar.pinned + GlassTabBar.searchable
//   - GlassMorphTrigger -> GlassModalSheet.show (cross-PR teardown pair)
//   - GlassSwipeActionScope + GlassGroupedSection + GlassSwipeActions +
//     GlassListTile + GlassSearchBar + GlassTextField + GlassFocusRegion
//     (cross-PR focus-node swap & teardown pair)
//   - GlassDatePicker.compact + GlassDisclosureGroup + GlassStepper +
//     GlassContextMenu + GlassAdaptiveScope
//   - Viewport resize/rotation + AppLifecycleState.inactive/paused/resumed +
//     abrupt full-tree unmount while a morphing sheet is still open.

import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() {
  testWidgets(
    'full-stack app composition survives morphing sheet, date popover, swipe, '
    'focus/controller swap, rotation, app pause/resume, and open-sheet unmount '
    'with zero leaks',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final searchBarCtrl = SearchableBottomBarController();
      final textCtrlA = TextEditingController(text: 'Query');
      final textCtrlB = TextEditingController(text: 'Updated');
      final focusA = FocusNode();
      final focusB = FocusNode();
      final editCtrl = GlassEditController();
      addTearDown(() {
        searchBarCtrl.dispose();
        textCtrlB.dispose();
        focusB.dispose();
        editCtrl.dispose();
      });

      var tabIndex = 0;
      var searchActive = false;
      var stepperValue = 2.0;
      var useSecondInput = false;
      late StateSetter setSheetState;

      await tester.pumpWidget(
        GlassTheme(
          data: const GlassThemeData.ios27(),
          child: GlassAdaptiveScope(
            child: CupertinoApp(
              builder: (context, child) => GlassNavigationShell(
                child: child ?? const SizedBox.shrink(),
              ),
              home: StatefulBuilder(
                builder: (pageCtx, setPageState) {
                  return CupertinoPageScaffold(
                    navigationBar: GlassAppBar.pinned(
                      title: const Text('Dashboard'),
                      actions: [
                        GlassBarItem.icon(
                          icon: const Icon(CupertinoIcons.add),
                          label: 'Compose',
                          onTap: () {},
                        ),
                      ],
                    ),
                    child: Stack(
                      children: [
                        ListView(
                          padding: const EdgeInsets.fromLTRB(16, 100, 16, 120),
                          children: [
                            Center(
                              child: GlassMorphTrigger(
                                builder: (ctx, anchor) => GlassButton.custom(
                                  child: const Text('Open Sheet'),
                                  onTap: () {
                                    GlassModalSheet.show<void>(
                                      context: ctx,
                                      morphFrom: anchor,
                                      builder: (sheetCtx) => StatefulBuilder(
                                        builder: (sCtx, sSetState) {
                                          setSheetState = sSetState;
                                          return GlassEditScope(
                                            controller: editCtrl,
                                            child: GlassSwipeActionScope(
                                              child: ListView(
                                                padding:
                                                    const EdgeInsets.all(16),
                                                children: [
                                                  GlassSearchBar(
                                                    controller: useSecondInput
                                                        ? textCtrlB
                                                        : textCtrlA,
                                                    focusNode: useSecondInput
                                                        ? focusB
                                                        : focusA,
                                                    showsCancelButton: true,
                                                  ),
                                                  const SizedBox(height: 12),
                                                  GlassTextField(
                                                    controller: useSecondInput
                                                        ? textCtrlB
                                                        : null,
                                                    focusNode: useSecondInput
                                                        ? focusB
                                                        : null,
                                                    placeholder: 'Notes',
                                                  ),
                                                  const SizedBox(height: 12),
                                                  GlassDatePicker.compact(
                                                    initialDateTime:
                                                        DateTime(2026, 7, 10),
                                                    mode: GlassDatePickerMode
                                                        .dateAndTime,
                                                    onDateTimeChanged: (_) {},
                                                  ),
                                                  const SizedBox(height: 12),
                                                  GlassGroupedSection(
                                                    children: [
                                                      GlassSwipeActions(
                                                        onDismissed: () {},
                                                        trailingActions: [
                                                          GlassSwipeAction(
                                                            icon: const Icon(
                                                              CupertinoIcons
                                                                  .trash,
                                                            ),
                                                            label: const Text(
                                                              'Delete',
                                                            ),
                                                            isDestructive: true,
                                                            onTap: () {},
                                                          ),
                                                        ],
                                                        child: GlassListTile(
                                                          title: const Text(
                                                            'Inbox Item',
                                                          ),
                                                          onDelete: () {},
                                                          contextMenuActions: [
                                                            GlassMenuItem(
                                                              title: 'Archive',
                                                              onTap: () {},
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                      GlassDisclosureGroup(
                                                        title: const Text(
                                                          'Options',
                                                        ),
                                                        children: [
                                                          Padding(
                                                            padding:
                                                                const EdgeInsets
                                                                    .all(8),
                                                            child: GlassStepper(
                                                              value:
                                                                  stepperValue,
                                                              min: 0,
                                                              max: 5,
                                                              onChanged: (v) =>
                                                                  sSetState(
                                                                () =>
                                                                    stepperValue =
                                                                        v,
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: GlassTabBar.searchable(
                            tabs: const [
                              GlassTab(
                                icon: Icon(CupertinoIcons.house),
                                label: 'Home',
                              ),
                              GlassTab(
                                icon: Icon(CupertinoIcons.settings),
                                label: 'Settings',
                              ),
                            ],
                            selectedIndex: tabIndex,
                            onTabSelected: (i) =>
                                setPageState(() => tabIndex = i),
                            controller: searchBarCtrl,
                            isSearchActive: searchActive,
                            searchConfig: GlassSearchBarConfig(
                              onSearchToggle: (active) =>
                                  setPageState(() => searchActive = active),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Present morphing GlassModalSheet out of GlassMorphTrigger inside
      //    GlassNavigationShell.
      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();
      expect(find.text('Inbox Item'), findsOneWidget);

      // 2. Open and interact with GlassDatePicker.compact popover inside sheet.
      await tester.tap(find.text('Jul 10, 2026'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      // 3. Swap GlassSearchBar & GlassTextField controllers/focusNodes live
      //    and immediately dispose the retired external A instances.
      setSheetState(() => useSecondInput = true);
      await tester.pump();
      textCtrlA.dispose();
      focusA.dispose();
      focusB.requestFocus();
      await tester.pump();

      // 4. Drag GlassSwipeActions row inside sheet.
      final rowCenter = tester.getCenter(find.text('Inbox Item'));
      final drag = await tester.startGesture(rowCenter);
      await drag.moveBy(const Offset(-80, 0));
      await tester.pump(const Duration(milliseconds: 32));
      await drag.up();
      await tester.pumpAndSettle();

      // 5. Simulate viewport rotation (portrait -> landscape -> portrait).
      tester.view.physicalSize = const Size(844, 390);
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();

      // 6. Simulate app backgrounding and foregrounding (valid Flutter
      //    AppLifecycleListener state machine) while sheet + shell are active.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // 7. Tear down the entire app root while the morphing sheet is STILL
      //    open — verifies child-before-parent GlassMorphTrigger /
      //    GlassNavigationShell and GlassTextField / GlassFocusRegion cleanup.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}

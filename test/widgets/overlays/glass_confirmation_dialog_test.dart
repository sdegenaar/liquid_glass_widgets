import 'dart:ui' show SemanticsRole;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/widgets/overlays/glass_alert_platter.dart';

class _FrenchCupertinoLocalizations extends DefaultCupertinoLocalizations {
  const _FrenchCupertinoLocalizations();

  @override
  String get cancelButtonLabel => 'Annuler';
}

class _FrenchCupertinoLocalizationsDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const _FrenchCupertinoLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      SynchronousFuture<CupertinoLocalizations>(
        const _FrenchCupertinoLocalizations(),
      );

  @override
  bool shouldReload(_FrenchCupertinoLocalizationsDelegate old) => false;
}

void _setPhoneViewport(
  WidgetTester tester, {
  Size size = const Size(402, 874),
  EdgeInsets padding = const EdgeInsets.only(top: 59, bottom: 34),
}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.view.padding = FakeViewPadding(
    top: padding.top,
    bottom: padding.bottom,
    left: padding.left,
    right: padding.right,
  );
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.view.resetPadding();
  });
}

Widget _harness({
  required Widget child,
  GlassThemeData theme = const GlassThemeData.ios27(),
  Brightness brightness = Brightness.light,
  bool disableAnimations = false,
  bool highContrast = false,
}) {
  return GlassTheme(
    data: theme,
    child: CupertinoApp(
      theme: CupertinoThemeData(brightness: brightness),
      builder: (context, appChild) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          platformBrightness: brightness,
          disableAnimations: disableAnimations,
          highContrast: highContrast,
        ),
        child: GlassAccessibilityScope(child: appChild!),
      ),
      home: CupertinoPageScaffold(child: child),
    ),
  );
}

void main() {
  group('GlassConfirmationDialogAction', () {
    test('defaults match iOS confirmation dialog contract', () {
      var called = false;
      final action = GlassConfirmationDialogAction(
        label: 'Share',
        onPressed: () => called = true,
      );

      expect(action.label, 'Share');
      expect(action.icon, isNull);
      expect(action.isDestructive, isFalse);
      expect(action.isPrimary, isFalse);
      expect(action.tintColor, isNull);
      expect(action.foregroundColor, isNull);
      expect(action.dismissOnPress, isTrue);

      action.onPressed!();
      expect(called, isTrue);
    });

    test('accepts null onPressed for disabled action', () {
      const action = GlassConfirmationDialogAction(
        label: 'Disabled',
        onPressed: null,
        isPrimary: true,
      );
      expect(action.onPressed, isNull);
    });
  });

  group('showGlassConfirmationDialog — unanchored (centered 320 pt platter)',
      () {
    testWidgets('shows title, message, stacked actions, and Cancel by default',
        (tester) async {
      await tester.pumpWidget(
        _harness(
          child: Builder(
            builder: (context) => Center(
              child: CupertinoButton(
                onPressed: () => showGlassConfirmationDialog<void>(
                  context: context,
                  title: 'Delete Draft?',
                  message: 'This draft cannot be recovered once deleted.',
                  actions: [
                    GlassConfirmationDialogAction(
                      label: 'Save Draft',
                      onPressed: () {},
                    ),
                    GlassConfirmationDialogAction(
                      label: 'Delete Draft',
                      isDestructive: true,
                      onPressed: () {},
                    ),
                  ],
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Delete Draft?'), findsOneWidget);
      expect(
        find.text('This draft cannot be recovered once deleted.'),
        findsOneWidget,
      );
      expect(find.text('Save Draft'), findsOneWidget);
      expect(find.text('Delete Draft'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);

      // Platter width matches calibrated 320 pt centered width.
      final cardRect = tester.getRect(find.byType(GlassContainer));
      expect(cardRect.width, closeTo(kGlassAlertPlatterWidth, 1.0));

      // Actions stack vertically even when labels are short.
      final saveY = tester.getCenter(find.text('Save Draft')).dy;
      final deleteY = tester.getCenter(find.text('Delete Draft')).dy;
      final cancelY = tester.getCenter(find.text('Cancel')).dy;
      expect(saveY, lessThan(deleteY));
      expect(deleteY, lessThan(cancelY));

      // Tapping Cancel dismisses the dialog.
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Delete Draft?'), findsNothing);
    });

    testWidgets('respects custom cancelLabel and showCancelButton: false',
        (tester) async {
      await tester.pumpWidget(
        _harness(
          child: Builder(
            builder: (context) => Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CupertinoButton(
                  onPressed: () => showGlassConfirmationDialog<void>(
                    context: context,
                    title: 'Custom Cancel',
                    cancelLabel: 'Keep Editing',
                    actions: [
                      GlassConfirmationDialogAction(
                        label: 'Discard',
                        isDestructive: true,
                        onPressed: () {},
                      ),
                    ],
                  ),
                  child: const Text('Custom'),
                ),
                CupertinoButton(
                  onPressed: () => showGlassConfirmationDialog<void>(
                    context: context,
                    title: 'No Cancel',
                    showCancelButton: false,
                    actions: [
                      GlassConfirmationDialogAction(
                        label: 'Proceed',
                        onPressed: () {},
                      ),
                    ],
                  ),
                  child: const Text('Hidden'),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();
      expect(find.text('Keep Editing'), findsOneWidget);
      expect(find.text('Cancel'), findsNothing);

      await tester.tap(find.text('Keep Editing'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hidden'));
      await tester.pumpAndSettle();
      expect(find.text('No Cancel'), findsOneWidget);
      expect(find.text('Cancel'), findsNothing);
    });

    testWidgets(
        'auto-dismisses on action tap without double-popping when onPressed returns a value',
        (tester) async {
      String? result;
      var homeVisible = true;

      await tester.pumpWidget(
        _harness(
          child: Builder(
            builder: (context) => Center(
              child: CupertinoButton(
                onPressed: () async {
                  result = await showGlassConfirmationDialog<String>(
                    context: context,
                    title: 'Pick Format',
                    actions: [
                      GlassConfirmationDialogAction(
                        label: 'PNG',
                        onPressed: () => Navigator.of(context).pop('png'),
                      ),
                      GlassConfirmationDialogAction(
                        label: 'Keep Open',
                        dismissOnPress: false,
                        onPressed: () => result = 'kept',
                      ),
                    ],
                  );
                  homeVisible = context.mounted;
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // dismissOnPress: false keeps the dialog mounted.
      await tester.tap(find.text('Keep Open'));
      await tester.pumpAndSettle();
      expect(result, 'kept');
      expect(find.text('Pick Format'), findsOneWidget);

      // Action that calls Navigator.pop(context, 'png') returns value and
      // does not double-pop the underlying page.
      await tester.tap(find.text('PNG'));
      await tester.pumpAndSettle();
      expect(result, 'png');
      expect(find.text('Pick Format'), findsNothing);
      expect(find.text('Open'), findsOneWidget);
      expect(homeVisible, isTrue);
    });

    testWidgets(
        'disabled action ignores taps and primary action activates on Enter',
        (tester) async {
      var primaryActivated = false;

      await tester.pumpWidget(
        _harness(
          child: Builder(
            builder: (context) => Center(
              child: CupertinoButton(
                onPressed: () => showGlassConfirmationDialog<void>(
                  context: context,
                  title: 'Publish?',
                  actions: [
                    const GlassConfirmationDialogAction(
                      label: 'Unavailable',
                      onPressed: null,
                    ),
                    GlassConfirmationDialogAction(
                      label: 'Publish Now',
                      isPrimary: true,
                      onPressed: () => primaryActivated = true,
                    ),
                  ],
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Tapping disabled action does nothing and keeps dialog open.
      await tester.tap(find.text('Unavailable'));
      await tester.pumpAndSettle();
      expect(find.text('Publish?'), findsOneWidget);

      // Pressing Enter activates the single enabled primary action & dismisses.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(primaryActivated, isTrue);
      expect(find.text('Publish?'), findsNothing);
    });

    testWidgets('scrolls long header while keeping actions pinned',
        (tester) async {
      final longMessage =
          List.filled(40, 'Long confirmation detail line.').join(' ');

      await tester.pumpWidget(
        _harness(
          child: Builder(
            builder: (context) => Center(
              child: CupertinoButton(
                onPressed: () => showGlassConfirmationDialog<void>(
                  context: context,
                  title: 'Terms & Archive',
                  message: longMessage,
                  actions: [
                    GlassConfirmationDialogAction(
                      label: 'Confirm',
                      onPressed: () {},
                    ),
                  ],
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Confirm'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
    });
  });

  group('showGlassConfirmationDialog — source-anchored popover', () {
    testWidgets(
        'morphFrom renders calibrated 240 pt platter, omits Cancel by default, empties trigger while open, and restores on dismiss',
        (tester) async {
      _setPhoneViewport(tester);
      GlassMorphAnchor? capturedAnchor;
      var saved = false;

      await tester.pumpWidget(
        _harness(
          child: Align(
            alignment: Alignment.topRight,
            child: Padding(
              padding: const EdgeInsets.only(top: 68, right: 16),
              child: GlassMorphTrigger(
                builder: (context, anchor) {
                  capturedAnchor = anchor;
                  return SizedBox(
                    width: 44,
                    height: 44,
                    child: CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () => showGlassConfirmationDialog<void>(
                        context: context,
                        morphFrom: anchor,
                        title: 'Delete Draft?',
                        message: 'This draft cannot be recovered once deleted.',
                        actions: [
                          GlassConfirmationDialogAction(
                            label: 'Save Draft',
                            onPressed: () => saved = true,
                          ),
                          GlassConfirmationDialogAction(
                            label: 'Delete Draft',
                            isDestructive: true,
                            onPressed: () {},
                          ),
                        ],
                      ),
                      child: const Icon(CupertinoIcons.ellipsis),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );

      expect(capturedAnchor, isNotNull);
      expect(capturedAnchor!.isPresenting, isFalse);

      await tester.tap(find.byIcon(CupertinoIcons.ellipsis));
      await tester.pumpAndSettle();

      expect(capturedAnchor!.isPresenting, isTrue);
      expect(find.text('Delete Draft?'), findsOneWidget);
      expect(find.text('Save Draft'), findsOneWidget);
      expect(find.text('Delete Draft'), findsOneWidget);
      // Native iOS 26/27 omits Cancel when anchored.
      expect(find.text('Cancel'), findsNothing);

      // Anchored platter matches calibrated 240 pt width & stays inside screen.
      final platterRect = tester.getRect(find.byType(GlassAlertPlatterCard));
      expect(platterRect.width, closeTo(kGlassConfirmationPopoverWidth, 1.0));
      expect(platterRect.right, lessThanOrEqualTo(402.0 - 10.0 + 0.5));
      expect(platterRect.top, greaterThanOrEqualTo(59.0 - 0.5));

      // Tapping an action runs its callback, dismisses, and restores trigger.
      await tester.tap(find.text('Save Draft'));
      await tester.pumpAndSettle();

      expect(saved, isTrue);
      expect(find.text('Delete Draft?'), findsNothing);
      expect(capturedAnchor!.isPresenting, isFalse);
    });

    testWidgets(
        'anchored dialog allows explicit showCancelButton: true and barrier tap dismissal',
        (tester) async {
      _setPhoneViewport(tester);
      await tester.pumpWidget(
        _harness(
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: 80, left: 20),
              child: GlassMorphTrigger(
                builder: (context, anchor) => CupertinoButton(
                  onPressed: () => showGlassConfirmationDialog<void>(
                    context: context,
                    morphFrom: anchor,
                    showCancelButton: true,
                    title: 'Anchored With Cancel',
                    actions: [
                      GlassConfirmationDialogAction(
                        label: 'Action',
                        onPressed: () {},
                      ),
                    ],
                  ),
                  child: const Text('Trigger'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();

      expect(find.text('Anchored With Cancel'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);

      // Tap outside the popover (bottom-right of viewport) to dismiss.
      await tester.tapAt(const Offset(350, 750));
      await tester.pumpAndSettle();

      expect(find.text('Anchored With Cancel'), findsNothing);
    });

    testWidgets('barrierDismissible: false prevents outside tap dismissal',
        (tester) async {
      _setPhoneViewport(tester);
      await tester.pumpWidget(
        _harness(
          child: Center(
            child: Builder(
              builder: (context) => CupertinoButton(
                onPressed: () => showGlassConfirmationDialog<void>(
                  context: context,
                  morphFromRect: const Rect.fromLTWH(20, 100, 44, 44),
                  barrierDismissible: false,
                  title: 'Locked Dialog',
                  actions: [
                    GlassConfirmationDialogAction(
                      label: 'Acknowledge',
                      onPressed: () {},
                    ),
                  ],
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('Locked Dialog'), findsOneWidget);

      // Outside tap should not dismiss.
      await tester.tapAt(const Offset(350, 750));
      await tester.pumpAndSettle();
      expect(find.text('Locked Dialog'), findsOneWidget);

      // Tapping action dismisses cleanly.
      await tester.tap(find.text('Acknowledge'));
      await tester.pumpAndSettle();
      expect(find.text('Locked Dialog'), findsNothing);
    });

    testWidgets('bottom-edge trigger flips upward and clamps inside safe area',
        (tester) async {
      _setPhoneViewport(tester);
      await tester.pumpWidget(
        _harness(
          child: Align(
            alignment: Alignment.bottomRight,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 50, right: 16),
              child: GlassMorphTrigger(
                builder: (context, anchor) => CupertinoButton(
                  onPressed: () => showGlassConfirmationDialog<void>(
                    context: context,
                    morphFrom: anchor,
                    title: 'Bottom Action',
                    message: 'Should open upward inside safe area.',
                    actions: [
                      GlassConfirmationDialogAction(
                        label: 'Confirm',
                        onPressed: () {},
                      ),
                      GlassConfirmationDialogAction(
                        label: 'Delete',
                        isDestructive: true,
                        onPressed: () {},
                      ),
                    ],
                  ),
                  child: const Text('Bottom'),
                ),
              ),
            ),
          ),
        ),
      );

      final triggerRect = tester.getRect(find.text('Bottom'));
      await tester.tap(find.text('Bottom'));
      await tester.pumpAndSettle();

      final platterRect = tester.getRect(find.byType(GlassAlertPlatterCard));
      // Opened upward (platter top is well above trigger top).
      expect(platterRect.top, lessThan(triggerRect.top));
      // Clamped above bottom safe area (874 - 34 - 10 = 830).
      expect(platterRect.bottom, lessThanOrEqualTo(874.0 - 34.0 - 10.0 + 0.5));
      expect(platterRect.right, lessThanOrEqualTo(402.0 - 10.0 + 0.5));
    });

    testWidgets(
        'restores GlassMorphTrigger anchor when route is abruptly removed',
        (tester) async {
      GlassMorphAnchor? capturedAnchor;
      late BuildContext rootContext;

      await tester.pumpWidget(
        _harness(
          child: Builder(
            builder: (context) {
              rootContext = context;
              return Center(
                child: GlassMorphTrigger(
                  builder: (ctx, anchor) {
                    capturedAnchor = anchor;
                    return CupertinoButton(
                      onPressed: () => showGlassConfirmationDialog<void>(
                        context: ctx,
                        morphFrom: anchor,
                        title: 'Abrupt Tear-down',
                        actions: [
                          GlassConfirmationDialogAction(
                            label: 'Done',
                            onPressed: () {},
                          ),
                        ],
                      ),
                      child: const Text('Open'),
                    );
                  },
                ),
              );
            },
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(capturedAnchor!.isPresenting, isTrue);

      // Abruptly replace route stack without normal closing morph.
      Navigator.of(rootContext, rootNavigator: true).pushAndRemoveUntil<void>(
        CupertinoPageRoute<void>(
          builder: (_) => const Center(child: Text('Replaced')),
        ),
        (route) => route.isFirst,
      );
      await tester.pumpAndSettle();

      expect(capturedAnchor!.isPresenting, isFalse);
    });

    testWidgets('respects Reduce Motion and ESC key dismissal', (tester) async {
      String? result;
      await tester.pumpWidget(
        _harness(
          disableAnimations: true,
          child: Center(
            child: Builder(
              builder: (context) => CupertinoButton(
                onPressed: () async {
                  result = await showGlassConfirmationDialog<String>(
                    context: context,
                    morphFromRect: const Rect.fromLTWH(160, 200, 80, 44),
                    title: 'Reduced Motion',
                    actions: [
                      GlassConfirmationDialogAction(
                        label: 'Select',
                        onPressed: () => Navigator.of(context).pop('selected'),
                      ),
                    ],
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      // Frame 0 measures; frame 1 immediately shows at full settled state.
      await tester.pump();
      await tester.pump();

      expect(find.text('Reduced Motion'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump();

      expect(find.text('Reduced Motion'), findsNothing);
      expect(result, isNull);
    });

    testWidgets('exposes dialog semantics role and live brightness sync',
        (tester) async {
      final brightnessNotifier = ValueNotifier<Brightness>(Brightness.light);
      addTearDown(brightnessNotifier.dispose);

      await tester.pumpWidget(
        ValueListenableBuilder<Brightness>(
          valueListenable: brightnessNotifier,
          builder: (context, brightness, _) => _harness(
            brightness: brightness,
            child: Center(
              child: Builder(
                builder: (ctx) => CupertinoButton(
                  onPressed: () => showGlassConfirmationDialog<void>(
                    context: ctx,
                    morphFromRect: const Rect.fromLTWH(160, 120, 44, 44),
                    title: 'Theme Sync',
                    actions: [
                      GlassConfirmationDialogAction(
                        label: 'Keep',
                        onPressed: () {},
                      ),
                    ],
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      final semanticsHandle = tester.ensureSemantics();
      try {
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        final dialogSemantics = find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.role == SemanticsRole.dialog,
        );
        expect(dialogSemantics, findsOneWidget);

        final lightTitle = tester.widget<Text>(find.text('Theme Sync'));
        expect(
          lightTitle.style?.color?.toARGB32(),
          CupertinoColors.label.color.toARGB32(),
        );

        // Flip brightness to dark while dialog stays open.
        brightnessNotifier.value = Brightness.dark;
        await tester.pumpAndSettle();

        final darkTitle = tester.widget<Text>(find.text('Theme Sync'));
        expect(
          darkTitle.style?.color?.toARGB32(),
          CupertinoColors.label.darkColor.toARGB32(),
        );
      } finally {
        semanticsHandle.dispose();
      }
    });

    testWidgets('asserts when both morphFrom and morphFromRect are passed',
        (tester) async {
      await tester.pumpWidget(
        _harness(
          child: Center(
            child: GlassMorphTrigger(
              builder: (context, anchor) => CupertinoButton(
                onPressed: () => showGlassConfirmationDialog<void>(
                  context: context,
                  morphFrom: anchor,
                  morphFromRect: const Rect.fromLTWH(0, 0, 44, 44),
                  actions: [
                    GlassConfirmationDialogAction(
                      label: 'OK',
                      onPressed: () {},
                    ),
                  ],
                ),
                child: const Text('Invalid'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Invalid'));
      expect(tester.takeException(), isA<AssertionError>());
    });

    testWidgets(
        're-clamps horizontally and shrinks width on viewport rotation / resize',
        (tester) async {
      // Start in landscape (874×402) with trigger on the far right.
      _setPhoneViewport(
        tester,
        size: const Size(874, 402),
        padding: const EdgeInsets.only(left: 59, right: 59, bottom: 21),
      );

      await tester.pumpWidget(
        _harness(
          child: Align(
            alignment: Alignment.topRight,
            child: Padding(
              padding: const EdgeInsets.only(top: 20, right: 64),
              child: GlassMorphTrigger(
                builder: (context, anchor) => CupertinoButton(
                  onPressed: () => showGlassConfirmationDialog<void>(
                    context: context,
                    morphFrom: anchor,
                    title: 'Rotate Me',
                    actions: [
                      GlassConfirmationDialogAction(
                        label: 'Keep',
                        onPressed: () {},
                      ),
                    ],
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      final landscapeRect = tester.getRect(find.byType(GlassAlertPlatterCard));
      expect(landscapeRect.right, greaterThan(500.0));

      // Rotate to portrait (402×874) while open — popover must stay on-screen.
      tester.view.physicalSize = const Size(402, 874);
      tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      await tester.pumpAndSettle();

      final portraitRect = tester.getRect(find.byType(GlassAlertPlatterCard));
      expect(portraitRect.right, lessThanOrEqualTo(402.0 - 10.0 + 0.5));
      expect(portraitRect.left, greaterThanOrEqualTo(10.0 - 0.5));

      // Shrink viewport narrower than 240 pt — platter width clamps cleanly.
      tester.view.physicalSize = const Size(220, 600);
      tester.view.padding = FakeViewPadding.zero;
      await tester.pumpAndSettle();

      final narrowRect = tester.getRect(find.byType(GlassAlertPlatterCard));
      expect(narrowRect.width, closeTo(200.0, 1.0));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'settled anchored platter mounts zero Opacity, OverflowBox, or ImageFiltered wrappers',
        (tester) async {
      _setPhoneViewport(tester);

      await tester.pumpWidget(
        _harness(
          child: Center(
            child: Builder(
              builder: (context) => CupertinoButton(
                onPressed: () => showGlassConfirmationDialog<void>(
                  context: context,
                  morphFromRect: const Rect.fromLTWH(160, 120, 44, 44),
                  title: 'Zero Opacity',
                  actions: [
                    GlassConfirmationDialogAction(
                      label: 'OK',
                      onPressed: () {},
                    ),
                  ],
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // No Opacity, OverflowBox, or enabled ImageFiltered should wrap the
      // settled card inside GlassContainer (AdaptiveGlass keeps a disabled
      // ImageFiltered(enabled: false) for state-preserving materialize).
      final platterElement = tester.element(find.byType(GlassAlertPlatterCard));
      final foundIdleMorphWrappers = <String>[];
      platterElement.visitAncestorElements((ancestor) {
        if (ancestor.widget is GlassContainer) return false;
        final w = ancestor.widget;
        if (w is Opacity ||
            w is OverflowBox ||
            (w is ImageFiltered && w.enabled)) {
          foundIdleMorphWrappers.add(w.toStringShort());
        }
        return true;
      });
      expect(foundIdleMorphWrappers, isEmpty);
    });

    testWidgets('uses localized CupertinoLocalizations cancelButtonLabel',
        (tester) async {
      await tester.pumpWidget(
        GlassTheme(
          data: const GlassThemeData.ios27(),
          child: CupertinoApp(
            localizationsDelegates: const [
              _FrenchCupertinoLocalizationsDelegate(),
            ],
            home: CupertinoPageScaffold(
              child: Center(
                child: Builder(
                  builder: (context) => CupertinoButton(
                    onPressed: () => showGlassConfirmationDialog<void>(
                      context: context,
                      title: 'Supprimer ?',
                      actions: [
                        GlassConfirmationDialogAction(
                          label: 'Supprimer',
                          isDestructive: true,
                          onPressed: () {},
                        ),
                      ],
                    ),
                    child: const Text('Ouvrir'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();

      expect(find.text('Annuler'), findsOneWidget);
      expect(find.text('Cancel'), findsNothing);
    });

    testWidgets('dynamic barrierColor updates live across brightness switches',
        (tester) async {
      _setPhoneViewport(tester);
      final brightnessNotifier = ValueNotifier<Brightness>(Brightness.light);
      addTearDown(brightnessNotifier.dispose);

      const dynamicBarrier = CupertinoDynamicColor.withBrightness(
        color: Color(0x220000FF),
        darkColor: Color(0x66FF0000),
      );

      await tester.pumpWidget(
        ValueListenableBuilder<Brightness>(
          valueListenable: brightnessNotifier,
          builder: (context, brightness, _) => _harness(
            brightness: brightness,
            child: Center(
              child: Builder(
                builder: (ctx) => CupertinoButton(
                  onPressed: () => showGlassConfirmationDialog<void>(
                    context: ctx,
                    morphFromRect: const Rect.fromLTWH(160, 120, 44, 44),
                    barrierColor: dynamicBarrier,
                    title: 'Dynamic Barrier',
                    actions: [
                      GlassConfirmationDialogAction(
                        label: 'OK',
                        onPressed: () {},
                      ),
                    ],
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      ColoredBox findBarrierBox() => tester.widget<ColoredBox>(
            find.byWidgetPredicate(
              (w) =>
                  w is ColoredBox &&
                  (w.color.toARGB32() == const Color(0x220000FF).toARGB32() ||
                      w.color.toARGB32() == const Color(0x66FF0000).toARGB32()),
            ),
          );

      expect(
        findBarrierBox().color.toARGB32(),
        const Color(0x220000FF).toARGB32(),
      );

      brightnessNotifier.value = Brightness.dark;
      await tester.pumpAndSettle();

      expect(
        findBarrierBox().color.toARGB32(),
        const Color(0x66FF0000).toARGB32(),
      );
    });

    testWidgets('frame-0 pop restores GlassMorphTrigger immediately',
        (tester) async {
      _setPhoneViewport(tester);
      GlassMorphAnchor? capturedAnchor;
      late BuildContext hostContext;

      await tester.pumpWidget(
        _harness(
          child: Center(
            child: GlassMorphTrigger(
              builder: (context, anchor) {
                capturedAnchor = anchor;
                hostContext = context;
                return CupertinoButton(
                  onPressed: () => showGlassConfirmationDialog<void>(
                    context: context,
                    morphFrom: anchor,
                    title: 'Early Pop',
                    actions: [
                      GlassConfirmationDialogAction(
                        label: 'OK',
                        onPressed: () {},
                      ),
                    ],
                  ),
                  child: const Text('Open'),
                );
              },
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      // Pump 1 frame (starts opening) and pop immediately before morph settles.
      await tester.pump();
      Navigator.of(hostContext, rootNavigator: true).pop();
      await tester.pumpAndSettle();

      expect(capturedAnchor!.isPresenting, isFalse);
      expect(find.text('Early Pop'), findsNothing);
    });

    testWidgets('asserts when actions is empty and showCancelButton is false',
        (tester) async {
      await tester.pumpWidget(
        _harness(
          child: Center(
            child: Builder(
              builder: (context) => CupertinoButton(
                onPressed: () => showGlassConfirmationDialog<void>(
                  context: context,
                  morphFromRect: const Rect.fromLTWH(100, 100, 44, 44),
                  actions: const [],
                ),
                child: const Text('Empty'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Empty'));
      expect(tester.takeException(), isA<AssertionError>());
    });
  });

  group('showGlassConfirmationDialog — arrowed popover (showArrow: true)', () {
    GlassContainer findArrowedContainer(WidgetTester tester) =>
        tester.widget<GlassContainer>(
          find.byWidgetPredicate(
            (w) =>
                w is GlassContainer &&
                w.shape is LiquidArrowedRoundedSuperellipse,
          ),
        );

    testWidgets(
        'places platter cleanly above a wide mid/lower-screen trigger row with 34 pt arrowed shape and keeps trigger visible',
        (tester) async {
      _setPhoneViewport(tester);
      GlassMorphAnchor? capturedAnchor;
      var deleted = false;

      await tester.pumpWidget(
        _harness(
          child: Align(
            alignment: const Alignment(0, 0.35),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: GlassMorphTrigger(
                builder: (context, anchor) {
                  capturedAnchor = anchor;
                  return SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: () => showGlassConfirmationDialog<void>(
                        context: context,
                        morphFrom: anchor,
                        showArrow: true,
                        title: 'Delete Entry?',
                        message: 'This action cannot be undone.',
                        actions: [
                          GlassConfirmationDialogAction(
                            label: 'Delete Entry',
                            isDestructive: true,
                            onPressed: () => deleted = true,
                          ),
                        ],
                      ),
                      child: const Text('Delete Row'),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );

      final triggerRect = tester.getRect(find.byType(GlassMorphTrigger));
      expect(triggerRect.width, closeTo(370.0, 1.0));
      expect(capturedAnchor!.isPresenting, isFalse);

      await tester.tap(find.text('Delete Row'));
      await tester.pumpAndSettle();

      // Trigger remains visible (never emptied) while arrowed popover is open.
      expect(capturedAnchor!.isPresenting, isFalse);
      expect(find.text('Delete Row'), findsOneWidget);
      expect(find.text('Delete Entry?'), findsOneWidget);
      expect(find.text('Delete Entry'), findsOneWidget);
      expect(find.text('Cancel'), findsNothing);

      final container = findArrowedContainer(tester);
      final shape = container.shape as LiquidArrowedRoundedSuperellipse;
      expect(shape.borderRadius, kGlassAlertPlatterCornerRadius);
      expect(shape.arrowDirection, AxisDirection.down);

      final outerRect = tester.getRect(find.byWidget(container));
      final bodyRect = tester.getRect(find.byType(GlassAlertPlatterCard));

      // Popover sits completely above triggerRect with exact arrow clearance.
      expect(outerRect.bottom, lessThanOrEqualTo(triggerRect.top + 0.5));
      expect(outerRect.overlaps(triggerRect), isFalse);
      expect(
        bodyRect.bottom,
        closeTo(
          triggerRect.top - LiquidArrowedRoundedSuperellipse.defaultArrowHeight,
          0.5,
        ),
      );
      expect(bodyRect.width, closeTo(kGlassConfirmationPopoverWidth, 1.0));
      // Arrow points directly at the horizontal center of the wide row.
      expect(
        shape.arrowCenter,
        closeTo(triggerRect.center.dx - outerRect.left, 0.5),
      );

      // Tapping action runs callback and dismisses cleanly.
      await tester.tap(find.text('Delete Entry'));
      await tester.pumpAndSettle();

      expect(deleted, isTrue);
      expect(find.text('Delete Entry?'), findsNothing);
      expect(capturedAnchor!.isPresenting, isFalse);
    });

    testWidgets(
        'auto-flips below (arrowDirection: up) when trigger is near the top edge',
        (tester) async {
      _setPhoneViewport(tester);

      await tester.pumpWidget(
        _harness(
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: 76, left: 16, right: 16),
              child: GlassMorphTrigger(
                builder: (context, anchor) => SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () => showGlassConfirmationDialog<void>(
                      context: context,
                      morphFrom: anchor,
                      showArrow: true,
                      title: 'Top Row Action',
                      message: 'Not enough room above the trigger.',
                      actions: [
                        GlassConfirmationDialogAction(
                          label: 'Confirm',
                          onPressed: () {},
                        ),
                      ],
                    ),
                    child: const Text('Top Row'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final triggerRect = tester.getRect(find.byType(GlassMorphTrigger));
      await tester.tap(find.text('Top Row'));
      await tester.pumpAndSettle();

      final container = findArrowedContainer(tester);
      final shape = container.shape as LiquidArrowedRoundedSuperellipse;
      expect(shape.arrowDirection, AxisDirection.up);

      final outerRect = tester.getRect(find.byWidget(container));
      final bodyRect = tester.getRect(find.byType(GlassAlertPlatterCard));

      expect(outerRect.top, greaterThanOrEqualTo(triggerRect.bottom - 0.5));
      expect(outerRect.overlaps(triggerRect), isFalse);
      expect(
        bodyRect.top,
        closeTo(
          triggerRect.bottom +
              LiquidArrowedRoundedSuperellipse.defaultArrowHeight,
          0.5,
        ),
      );
    });

    testWidgets(
        'respects explicit arrowEdge (top, bottom, leading, trailing) in LTR and RTL',
        (tester) async {
      // Wide landscape viewport so horizontal edges also have plenty of room.
      _setPhoneViewport(
        tester,
        size: const Size(874, 600),
        padding: EdgeInsets.zero,
      );

      Future<AxisDirection> openWith({
        required GlassPopoverArrowEdge edge,
        required TextDirection direction,
      }) async {
        await tester.pumpWidget(
          Directionality(
            textDirection: direction,
            child: _harness(
              child: Directionality(
                textDirection: direction,
                child: Center(
                  child: Builder(
                    builder: (context) => CupertinoButton(
                      onPressed: () => showGlassConfirmationDialog<void>(
                        context: context,
                        morphFromRect: const Rect.fromLTWH(415, 278, 44, 44),
                        showArrow: true,
                        arrowEdge: edge,
                        title: 'Explicit Edge',
                        actions: [
                          GlassConfirmationDialogAction(
                            label: 'Done',
                            onPressed: () {},
                          ),
                        ],
                      ),
                      child: const Text('Open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        final container = findArrowedContainer(tester);
        final shape = container.shape as LiquidArrowedRoundedSuperellipse;
        final outerRect = tester.getRect(find.byWidget(container));
        const trigger = Rect.fromLTWH(415, 278, 44, 44);
        expect(outerRect.overlaps(trigger), isFalse);

        final resolved = shape.arrowDirection;
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();
        return resolved;
      }

      expect(
        await openWith(
          edge: GlassPopoverArrowEdge.top,
          direction: TextDirection.ltr,
        ),
        AxisDirection.up,
      );
      expect(
        await openWith(
          edge: GlassPopoverArrowEdge.bottom,
          direction: TextDirection.ltr,
        ),
        AxisDirection.down,
      );
      expect(
        await openWith(
          edge: GlassPopoverArrowEdge.leading,
          direction: TextDirection.ltr,
        ),
        AxisDirection.left,
      );
      expect(
        await openWith(
          edge: GlassPopoverArrowEdge.trailing,
          direction: TextDirection.ltr,
        ),
        AxisDirection.right,
      );
      expect(
        await openWith(
          edge: GlassPopoverArrowEdge.leading,
          direction: TextDirection.rtl,
        ),
        AxisDirection.right,
      );
      expect(
        await openWith(
          edge: GlassPopoverArrowEdge.trailing,
          direction: TextDirection.rtl,
        ),
        AxisDirection.left,
      );
    });

    testWidgets(
        'clamps arrow offset safely inside flat span near left and right screen edges',
        (tester) async {
      _setPhoneViewport(tester);

      Future<void> verifyEdgeClamp(
        Rect triggerRect, {
        required double expectedCenter,
      }) async {
        await tester.pumpWidget(
          _harness(
            child: Center(
              child: Builder(
                builder: (context) => CupertinoButton(
                  onPressed: () => showGlassConfirmationDialog<void>(
                    context: context,
                    morphFromRect: triggerRect,
                    showArrow: true,
                    title: 'Edge Clamp',
                    actions: [
                      GlassConfirmationDialogAction(
                        label: 'OK',
                        onPressed: () {},
                      ),
                    ],
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        final container = findArrowedContainer(tester);
        final shape = container.shape as LiquidArrowedRoundedSuperellipse;
        final outerRect = tester.getRect(find.byWidget(container));

        expect(outerRect.left, greaterThanOrEqualTo(10.0 - 0.5));
        expect(outerRect.right, lessThanOrEqualTo(402.0 - 10.0 + 0.5));
        // Straight-run minimum inset = cornerRadius (34) + halfBaseWithFillet (16) = 50.
        expect(shape.arrowCenter, closeTo(expectedCenter, 0.5));
        expect(shape.arrowCenter, greaterThanOrEqualTo(50.0 - 0.1));
        expect(
          shape.arrowCenter,
          lessThanOrEqualTo(outerRect.width - 50.0 + 0.1),
        );

        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
      }

      // Near left edge (center.dx = 34 -> raw offset = 24 -> clamped to 50).
      await verifyEdgeClamp(
        const Rect.fromLTWH(12, 500, 44, 44),
        expectedCenter: 50.0,
      );
      // Near right edge (center.dx = 368 -> raw offset = 216 -> clamped to 190).
      await verifyEdgeClamp(
        const Rect.fromLTWH(346, 500, 44, 44),
        expectedCenter: 190.0,
      );
    });

    testWidgets(
        'falls back cleanly to centered 320 pt platter with no arrow when unanchored',
        (tester) async {
      await tester.pumpWidget(
        _harness(
          child: Center(
            child: Builder(
              builder: (context) => CupertinoButton(
                onPressed: () => showGlassConfirmationDialog<void>(
                  context: context,
                  showArrow: true,
                  arrowEdge: GlassPopoverArrowEdge.bottom,
                  title: 'Unanchored Arrow Flag',
                  actions: [
                    GlassConfirmationDialogAction(
                      label: 'Proceed',
                      onPressed: () {},
                    ),
                  ],
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Unanchored Arrow Flag'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      final container = tester.widget<GlassContainer>(
        find.byType(GlassContainer),
      );
      expect(container.shape, isNot(isA<LiquidArrowedRoundedSuperellipse>()));
      expect(
        tester.getRect(find.byType(GlassContainer)).width,
        closeTo(kGlassAlertPlatterWidth, 1.0),
      );
    });

    testWidgets(
        'respects Reduce Motion, ESC dismissal, and re-anchors on viewport rotation / resize',
        (tester) async {
      _setPhoneViewport(
        tester,
        size: const Size(874, 402),
        padding: const EdgeInsets.only(left: 59, right: 59, bottom: 21),
      );

      await tester.pumpWidget(
        _harness(
          disableAnimations: true,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 40),
              child: GlassMorphTrigger(
                builder: (context, anchor) => SizedBox(
                  width: 120,
                  height: 44,
                  child: CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () => showGlassConfirmationDialog<void>(
                      context: context,
                      morphFrom: anchor,
                      showArrow: true,
                      title: 'Reduced Arrow',
                      actions: [
                        GlassConfirmationDialogAction(
                          label: 'OK',
                          onPressed: () {},
                        ),
                      ],
                    ),
                    child: const Text('Anchor'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Anchor'));
      // Frame 0 measures; frame 1 settles immediately under Reduce Motion.
      await tester.pump();
      await tester.pump();

      expect(find.text('Reduced Arrow'), findsOneWidget);
      final beforeRect = tester.getRect(
        find.byWidget(findArrowedContainer(tester)),
      );
      expect(beforeRect.center.dx, closeTo(437.0, 1.5));

      // Rotate to portrait (402×874) — arrowed popover re-anchors to new center.
      tester.view.physicalSize = const Size(402, 874);
      tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      await tester.pump();
      await tester.pump();

      final afterRect = tester.getRect(
        find.byWidget(findArrowedContainer(tester)),
      );
      expect(afterRect.center.dx, closeTo(201.0, 1.5));
      expect(afterRect.right, lessThanOrEqualTo(402.0 - 10.0 + 0.5));
      expect(afterRect.left, greaterThanOrEqualTo(10.0 - 0.5));

      // Escape dismisses cleanly under Reduce Motion.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump();

      expect(find.text('Reduced Arrow'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'renders cleanly across standard, minimal, dark mode, and platformViewBackdrop',
        (tester) async {
      _setPhoneViewport(tester);

      for (final (quality, pvb, dark) in const [
        (GlassQuality.standard, false, false),
        (GlassQuality.standard, false, true),
        (GlassQuality.minimal, false, false),
        (GlassQuality.premium, true, true),
      ]) {
        await tester.pumpWidget(
          _harness(
            brightness: dark ? Brightness.dark : Brightness.light,
            child: Center(
              child: Builder(
                builder: (context) => CupertinoButton(
                  onPressed: () => showGlassConfirmationDialog<void>(
                    context: context,
                    morphFromRect: const Rect.fromLTWH(160, 480, 80, 44),
                    showArrow: true,
                    quality: quality,
                    platformViewBackdrop: pvb,
                    title: 'Tier Check',
                    actions: [
                      GlassConfirmationDialogAction(
                        label: 'Close',
                        onPressed: () {},
                      ),
                    ],
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(find.text('Tier Check'), findsOneWidget);
        expect(
          findArrowedContainer(tester).shape,
          isA<LiquidArrowedRoundedSuperellipse>(),
        );

        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        expect(find.text('Tier Check'), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets(
        'respects custom shape override and mounts zero idle Opacity/OverflowBox/ImageFiltered wrappers',
        (tester) async {
      _setPhoneViewport(tester);
      const customShape = LiquidRoundedRectangle(borderRadius: 18);

      await tester.pumpWidget(
        _harness(
          child: Center(
            child: Builder(
              builder: (context) => CupertinoButton(
                onPressed: () => showGlassConfirmationDialog<void>(
                  context: context,
                  morphFromRect: const Rect.fromLTWH(160, 480, 80, 44),
                  showArrow: true,
                  shape: customShape,
                  title: 'Custom Shape',
                  actions: [
                    GlassConfirmationDialogAction(
                      label: 'OK',
                      onPressed: () {},
                    ),
                  ],
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      final container = tester.widget<GlassContainer>(
        find.byType(GlassContainer),
      );
      expect(container.shape, customShape);

      final platterElement = tester.element(find.byType(GlassAlertPlatterCard));
      final foundIdleMorphWrappers = <String>[];
      platterElement.visitAncestorElements((ancestor) {
        if (ancestor.widget is GlassContainer) return false;
        final w = ancestor.widget;
        if (w is Opacity ||
            w is OverflowBox ||
            (w is ImageFiltered && w.enabled)) {
          foundIdleMorphWrappers.add(w.toStringShort());
        }
        return true;
      });
      expect(foundIdleMorphWrappers, isEmpty);
    });

    testWidgets(
        'stays within nested Navigator bounds when useRootNavigator is false',
        (tester) async {
      _setPhoneViewport(
        tester,
        size: const Size(800, 800),
        padding: EdgeInsets.zero,
      );

      final nestedNavKey = GlobalKey();
      await tester.pumpWidget(
        _harness(
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 100, top: 80),
              child: SizedBox(
                key: nestedNavKey,
                width: 340,
                height: 480,
                child: Navigator(
                  onGenerateRoute: (_) => CupertinoPageRoute<void>(
                    builder: (nestedContext) => Align(
                      alignment: Alignment.bottomRight,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 12, bottom: 24),
                        child: GlassMorphTrigger(
                          builder: (ctx, anchor) => SizedBox(
                            width: 60,
                            height: 44,
                            child: CupertinoButton(
                              padding: EdgeInsets.zero,
                              onPressed: () =>
                                  showGlassConfirmationDialog<void>(
                                context: ctx,
                                morphFrom: anchor,
                                showArrow: true,
                                useRootNavigator: false,
                                title: 'Nested Nav',
                                message: 'Must stay inside the nested pane.',
                                actions: [
                                  GlassConfirmationDialogAction(
                                    label: 'OK',
                                    onPressed: () {},
                                  ),
                                ],
                              ),
                              child: const Text('Nested'),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final paneRect = tester.getRect(find.byKey(nestedNavKey));
      expect(paneRect, const Rect.fromLTWH(100, 80, 340, 480));

      await tester.tap(find.text('Nested'));
      await tester.pumpAndSettle();

      final container = findArrowedContainer(tester);
      final outerRect = tester.getRect(find.byWidget(container));
      expect(outerRect.left, greaterThanOrEqualTo(paneRect.left + 10.0 - 0.5));
      expect(outerRect.right, lessThanOrEqualTo(paneRect.right - 10.0 + 0.5));
      expect(outerRect.top, greaterThanOrEqualTo(paneRect.top + 10.0 - 0.5));
      expect(outerRect.bottom, lessThanOrEqualTo(paneRect.bottom - 10.0 + 0.5));
    });

    testWidgets(
        'syncs custom LiquidArrowedRoundedSuperellipse arrowDirection, arrowCenter, and fillet half-base',
        (tester) async {
      _setPhoneViewport(tester);
      const customArrowed = LiquidArrowedRoundedSuperellipse(
        borderRadius: 24,
        arrowDirection: AxisDirection.down,
        arrowCenter: 10,
        arrowHeight: 18,
        arrowSlope: 1.1,
      );

      await tester.pumpWidget(
        _harness(
          child: Center(
            child: Builder(
              builder: (context) => CupertinoButton(
                onPressed: () => showGlassConfirmationDialog<void>(
                  context: context,
                  // Near top-left edge: cannot fit above (must flip to up) and
                  // arrowCenter must clamp to borderRadius + arrowFilletHalfBase.
                  morphFromRect: const Rect.fromLTWH(12, 76, 44, 44),
                  showArrow: true,
                  shape: customArrowed,
                  title: 'Custom Arrowed',
                  actions: [
                    GlassConfirmationDialogAction(
                      label: 'OK',
                      onPressed: () {},
                    ),
                  ],
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      final container = findArrowedContainer(tester);
      final shape = container.shape as LiquidArrowedRoundedSuperellipse;
      expect(shape.borderRadius, 24.0);
      expect(shape.arrowHeight, 18.0);
      expect(shape.arrowSlope, 1.1);
      expect(shape.arrowDirection, AxisDirection.up);
      expect(
        shape.arrowCenter,
        closeTo(24.0 + customArrowed.arrowFilletHalfBase, 0.5),
      );
    });

    testWidgets(
        'horizontal arrow wraps cleanly on first open and live width resize grows and shrinks height without overflow',
        (tester) async {
      // Part A: Narrow viewport with horizontal arrow forcing narrower body.
      _setPhoneViewport(
        tester,
        size: const Size(250, 600),
        padding: EdgeInsets.zero,
      );

      await tester.pumpWidget(
        _harness(
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(250, 600),
              textScaler: TextScaler.linear(1.45),
            ),
            child: Center(
              child: Builder(
                builder: (context) => CupertinoButton(
                  onPressed: () => showGlassConfirmationDialog<void>(
                    context: context,
                    morphFromRect: const Rect.fromLTWH(4, 280, 12, 44),
                    showArrow: true,
                    arrowEdge: GlassPopoverArrowEdge.leading,
                    title: 'Confirm Horizontal Wrapping Action',
                    message:
                        'Longer explanatory copy that wraps across extra lines when the horizontal arrow narrows the body.',
                    actions: [
                      GlassConfirmationDialogAction(
                        label: 'Delete Permanently Now',
                        isDestructive: true,
                        onPressed: () {},
                      ),
                    ],
                  ),
                  child: const Text('Open Narrow'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Narrow'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final narrowBody = tester.getRect(find.byType(GlassAlertPlatterCard));
      expect(narrowBody.width, lessThanOrEqualTo(250.0 - 20.0 - 13.0 + 0.5));
      await tester.tap(find.text('Delete Permanently Now'));
      await tester.pumpAndSettle();

      // Part B: Live viewport resize narrower -> taller, then wider -> shorter.
      tester.view.physicalSize = const Size(402, 700);
      tester.view.padding = FakeViewPadding.zero;

      await tester.pumpWidget(
        _harness(
          child: Center(
            child: Builder(
              builder: (context) => CupertinoButton(
                onPressed: () => showGlassConfirmationDialog<void>(
                  context: context,
                  morphFromRect: const Rect.fromLTWH(160, 560, 80, 44),
                  showArrow: true,
                  title: 'Resize Height Test Title',
                  message:
                      'One two three four five six seven eight nine ten eleven twelve thirteen fourteen.',
                  actions: [
                    GlassConfirmationDialogAction(
                      label: 'Confirm',
                      onPressed: () {},
                    ),
                  ],
                ),
                child: const Text('Open Resize'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Resize'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final wideBodyRect = tester.getRect(find.byType(GlassAlertPlatterCard));
      expect(wideBodyRect.width, closeTo(kGlassConfirmationPopoverWidth, 1.0));

      // Shrink viewport so platter width drops from 240 -> 180 and text wraps.
      tester.view.physicalSize = const Size(200, 700);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final shrunkBodyRect = tester.getRect(find.byType(GlassAlertPlatterCard));
      expect(shrunkBodyRect.width, closeTo(180.0, 1.0));
      expect(shrunkBodyRect.height, greaterThan(wideBodyRect.height + 10.0));

      // Expand back to 402 -> platter height must shrink back to original height.
      tester.view.physicalSize = const Size(402, 700);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final restoredBodyRect =
          tester.getRect(find.byType(GlassAlertPlatterCard));
      expect(restoredBodyRect.width, closeTo(wideBodyRect.width, 1.0));
      expect(restoredBodyRect.height, closeTo(wideBodyRect.height, 1.0));
    });

    testWidgets(
        'GlassQuality.standard keeps GlassContainer Element mounted across visibility <= 0.01 -> > 0.01',
        (tester) async {
      _setPhoneViewport(tester);

      await tester.pumpWidget(
        _harness(
          child: Center(
            child: Builder(
              builder: (context) => CupertinoButton(
                onPressed: () => showGlassConfirmationDialog<void>(
                  context: context,
                  morphFromRect: const Rect.fromLTWH(160, 480, 80, 44),
                  showArrow: true,
                  quality: GlassQuality.standard,
                  title: 'Stable Element',
                  actions: [
                    GlassConfirmationDialogAction(
                      label: 'OK',
                      onPressed: () {},
                    ),
                  ],
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      final arrowedFinder = find.byWidgetPredicate(
        (w) =>
            w is GlassContainer && w.shape is LiquidArrowedRoundedSuperellipse,
      );

      await tester.tap(find.text('Open'));
      // Frame 0: offstage measurement completes and starts spring at value 0.0.
      await tester.pump();
      // Frame 1: builds arrowed GlassContainer at visibility == 0.0 (<= 0.01).
      await tester.pump();
      expect(arrowedFinder, findsOneWidget);
      final elementAtFrame1 = tester.element(arrowedFinder);

      // Advance 16 ms so visibility crosses > 0.01 and contour rim appears.
      await tester.pump(const Duration(milliseconds: 16));
      final elementAt16ms = tester.element(arrowedFinder);
      expect(identical(elementAtFrame1, elementAt16ms), isTrue);

      await tester.pumpAndSettle();
      final elementAtSettled = tester.element(arrowedFinder);
      expect(identical(elementAtFrame1, elementAtSettled), isTrue);
    });

    testWidgets(
        'opts out of enclosing GlassBackdropGroup (GlassBackdropGroup.keyOf == null)',
        (tester) async {
      _setPhoneViewport(tester);
      const triggerKey = Key('grouped-trigger');

      await tester.pumpWidget(
        _harness(
          child: GlassBackdropGroup(
            child: Navigator(
              onGenerateRoute: (_) => CupertinoPageRoute<void>(
                builder: (nestedContext) => Center(
                  child: CupertinoButton(
                    key: triggerKey,
                    onPressed: () => showGlassConfirmationDialog<void>(
                      context: nestedContext,
                      morphFromRect: const Rect.fromLTWH(160, 480, 80, 44),
                      showArrow: true,
                      useRootNavigator: false,
                      title: 'Opted Out',
                      actions: [
                        GlassConfirmationDialogAction(
                          label: 'OK',
                          onPressed: () {},
                        ),
                      ],
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      // Confirm trigger sits inside an active GlassBackdropGroup.
      expect(
        GlassBackdropGroup.keyOf(tester.element(find.byKey(triggerKey))),
        isNotNull,
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      final containerElement = tester.element(
        find.byWidgetPredicate(
          (w) =>
              w is GlassContainer &&
              w.shape is LiquidArrowedRoundedSuperellipse,
        ),
      );
      expect(GlassBackdropGroup.keyOf(containerElement), isNull);
    });

    testWidgets(
        'width resize while keyboard is open does not permanently crush height after keyboard dismisses',
        (tester) async {
      _setPhoneViewport(tester, size: const Size(402, 874));
      addTearDown(tester.view.resetViewInsets);

      final longMessage = List.filled(
        3,
        'Detailed confirmation body line for keyboard resize.',
      ).join(' ');

      await tester.pumpWidget(
        _harness(
          child: Center(
            child: Builder(
              builder: (context) => CupertinoButton(
                onPressed: () => showGlassConfirmationDialog<void>(
                  context: context,
                  morphFromRect: const Rect.fromLTWH(80, 720, 80, 44),
                  showArrow: true,
                  title: 'Tall Keyboard Test',
                  message: longMessage,
                  actions: [
                    GlassConfirmationDialogAction(
                      label: 'Confirm',
                      onPressed: () {},
                    ),
                    GlassConfirmationDialogAction(
                      label: 'Delete',
                      isDestructive: true,
                      onPressed: () {},
                    ),
                  ],
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      final initialBody = tester.getRect(find.byType(GlassAlertPlatterCard));
      expect(initialBody.height, greaterThan(420.0));

      // Open keyboard (viewInsets.bottom = 450) -> platter clamps above keyboard.
      tester.view.viewInsets = const FakeViewPadding(bottom: 450);
      await tester.pumpAndSettle();
      final keyboardBody = tester.getRect(find.byType(GlassAlertPlatterCard));
      expect(keyboardBody.height, lessThan(360.0));

      // Narrow width while keyboard is still open (402 -> 240, body 240 -> 220).
      tester.view.physicalSize = const Size(240, 874);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final narrowKeyboardBody =
          tester.getRect(find.byType(GlassAlertPlatterCard));
      expect(narrowKeyboardBody.width, closeTo(220.0, 1.0));
      expect(narrowKeyboardBody.height, lessThan(360.0));

      // Dismiss keyboard -> height must restore to natural tall height (not stay crushed).
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final restoredBody = tester.getRect(find.byType(GlassAlertPlatterCard));
      expect(restoredBody.height, greaterThan(initialBody.height));
    });
  });
}

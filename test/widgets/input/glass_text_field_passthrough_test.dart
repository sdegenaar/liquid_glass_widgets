import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../shared/test_helpers.dart';

void main() {
  group('CupertinoTextField parameter passthrough (#714)', () {
    testWidgets(
      'GlassTextField forwards all non-decoration CupertinoTextField parameters',
      (tester) async {
        final controller = TextEditingController(text: 'hello');
        final focusNode = FocusNode();
        final undoController = UndoHistoryController();
        final scrollController = ScrollController();
        addTearDown(() {
          controller.dispose();
          focusNode.dispose();
          undoController.dispose();
          scrollController.dispose();
        });

        const groupId = Object();
        const strutStyle = StrutStyle(fontSize: 18, height: 1.4);
        const scrollPhysics = BouncingScrollPhysics();
        const scrollPadding = EdgeInsets.all(32);
        const cursorRadius = Radius.circular(6);
        const cursorColor = Color(0xFFE85D2A);
        const spellCheck = SpellCheckConfiguration.disabled();
        final contentInsertion = ContentInsertionConfiguration(
          onContentInserted: (_) {},
          allowedMimeTypes: const <String>['image/png'],
        );

        var tapCount = 0;
        var editingCompleteCount = 0;
        var tapUpOutsideCount = 0;

        await tester.pumpWidget(
          createTestApp(
            child: AdaptiveLiquidGlassLayer(
              settings: defaultTestGlassSettings,
              child: GlassTextField(
                groupId: groupId,
                controller: controller,
                focusNode: focusNode,
                undoController: undoController,
                obscureText: true,
                obscuringCharacter: '*',
                maxLines: 1,
                maxLength: 24,
                maxLengthEnforcement: MaxLengthEnforcement.enforced,
                showCursor: false,
                onEditingComplete: () => editingCompleteCount++,
                onTap: () => tapCount++,
                onTapUpOutside: (_) => tapUpOutsideCount++,
                smartDashesType: SmartDashesType.disabled,
                smartQuotesType: SmartQuotesType.disabled,
                strutStyle: strutStyle,
                textAlign: TextAlign.end,
                textAlignVertical: TextAlignVertical.bottom,
                textDirection: TextDirection.rtl,
                cursorWidth: 3.5,
                cursorHeight: 20.0,
                cursorRadius: cursorRadius,
                cursorOpacityAnimates: false,
                cursorColor: cursorColor,
                selectionHeightStyle: ui.BoxHeightStyle.max,
                selectionWidthStyle: ui.BoxWidthStyle.max,
                keyboardAppearance: Brightness.dark,
                scrollPadding: scrollPadding,
                dragStartBehavior: DragStartBehavior.down,
                enableInteractiveSelection: false,
                selectAllOnFocus: true,
                scrollController: scrollController,
                scrollPhysics: scrollPhysics,
                contentInsertionConfiguration: contentInsertion,
                clipBehavior: Clip.antiAlias,
                restorationId: 'glass_field_restore',
                stylusHandwritingEnabled: false,
                enableIMEPersonalizedLearning: false,
                spellCheckConfiguration: spellCheck,
              ),
            ),
          ),
        );

        final cupertino =
            tester.widget<CupertinoTextField>(find.byType(CupertinoTextField));
        expect(cupertino.groupId, same(groupId));
        expect(cupertino.controller, same(controller));
        expect(cupertino.focusNode, same(focusNode));
        expect(cupertino.undoController, same(undoController));
        expect(cupertino.obscureText, isTrue);
        expect(cupertino.obscuringCharacter, '*');
        expect(cupertino.maxLines, 1);
        expect(cupertino.maxLength, 24);
        expect(cupertino.maxLengthEnforcement, MaxLengthEnforcement.enforced);
        expect(cupertino.showCursor, isFalse);
        expect(cupertino.smartDashesType, SmartDashesType.disabled);
        expect(cupertino.smartQuotesType, SmartQuotesType.disabled);
        expect(cupertino.strutStyle, strutStyle);
        expect(cupertino.textAlign, TextAlign.end);
        expect(cupertino.textAlignVertical, TextAlignVertical.bottom);
        expect(cupertino.textDirection, TextDirection.rtl);
        expect(cupertino.cursorWidth, 3.5);
        expect(cupertino.cursorHeight, 20.0);
        expect(cupertino.cursorRadius, cursorRadius);
        expect(cupertino.cursorOpacityAnimates, isFalse);
        expect(cupertino.cursorColor, cursorColor);
        expect(cupertino.selectionHeightStyle, ui.BoxHeightStyle.max);
        expect(cupertino.selectionWidthStyle, ui.BoxWidthStyle.max);
        expect(cupertino.keyboardAppearance, Brightness.dark);
        expect(cupertino.scrollPadding, scrollPadding);
        expect(cupertino.dragStartBehavior, DragStartBehavior.down);
        expect(cupertino.enableInteractiveSelection, isFalse);
        expect(cupertino.selectAllOnFocus, isTrue);
        expect(cupertino.scrollController, same(scrollController));
        expect(cupertino.scrollPhysics, same(scrollPhysics));
        expect(cupertino.contentInsertionConfiguration, same(contentInsertion));
        expect(cupertino.clipBehavior, Clip.antiAlias);
        expect(cupertino.restorationId, 'glass_field_restore');
        expect(cupertino.stylusHandwritingEnabled, isFalse);
        expect(cupertino.enableIMEPersonalizedLearning, isFalse);
        expect(cupertino.spellCheckConfiguration, same(spellCheck));
        expect(cupertino.onTap, isNotNull);
        expect(cupertino.onEditingComplete, isNotNull);
        expect(cupertino.onTapUpOutside, isNotNull);

        cupertino.onTap!();
        cupertino.onEditingComplete!();
        cupertino.onTapUpOutside!(const PointerDownEvent());
        expect(tapCount, 1);
        expect(editingCompleteCount, 1);
        expect(tapUpOutsideCount, 1);
      },
    );

    testWidgets(
      'GlassTextField supports maxLines: null and expands: true in fixed and parent-constrained heights',
      (tester) async {
        await tester.pumpWidget(
          createTestApp(
            child: AdaptiveLiquidGlassLayer(
              settings: defaultTestGlassSettings,
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GlassTextField(
                    key: Key('fixed_expands_glass'),
                    height: 140,
                    expands: true,
                    maxLines: null,
                    prefixIcon: Icon(CupertinoIcons.doc_text),
                    suffixIcon: Icon(CupertinoIcons.paperplane),
                    placeholder: 'Notes',
                  ),
                  SizedBox(height: 12),
                  SizedBox(
                    height: 140,
                    child: GlassTextField(
                      key: Key('parent_expands_solid'),
                      surfaceStyle: GlassSurfaceStyle.solid,
                      expands: true,
                      maxLines: null,
                      bottom: SizedBox(height: 28, child: Text('Toolbar')),
                    ),
                  ),
                  SizedBox(height: 12),
                  GlassTextField(
                    key: Key('unbounded_lines'),
                    maxLines: null,
                    placeholder: 'Auto grow',
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);

        final fixedField = tester.widget<CupertinoTextField>(
          find.descendant(
            of: find.byKey(const Key('fixed_expands_glass')),
            matching: find.byType(CupertinoTextField),
          ),
        );
        expect(fixedField.expands, isTrue);
        expect(fixedField.maxLines, isNull);
        expect(fixedField.minLines, isNull);

        final parentField = tester.widget<CupertinoTextField>(
          find.descendant(
            of: find.byKey(const Key('parent_expands_solid')),
            matching: find.byType(CupertinoTextField),
          ),
        );
        expect(parentField.expands, isTrue);
        expect(parentField.maxLines, isNull);

        final unboundedField = tester.widget<CupertinoTextField>(
          find.descendant(
            of: find.byKey(const Key('unbounded_lines')),
            matching: find.byType(CupertinoTextField),
          ),
        );
        expect(unboundedField.expands, isFalse);
        expect(unboundedField.maxLines, isNull);
      },
    );

    test('GlassTextField validates CupertinoTextField invariants', () {
      expect(
        () => GlassTextField(obscuringCharacter: '**'),
        throwsAssertionError,
      );
      expect(
        () => GlassTextField(expands: true, maxLines: 1),
        throwsAssertionError,
      );
      expect(
        () => GlassTextField(obscureText: true, maxLines: 2),
        throwsAssertionError,
      );
      expect(
        () => GlassTextField(maxLength: 0),
        throwsAssertionError,
      );
    });

    testWidgets(
      'GlassTextField.search forwards non-decoration CupertinoTextField parameters',
      (tester) async {
        final undoController = UndoHistoryController();
        final scrollController = ScrollController();
        addTearDown(() {
          undoController.dispose();
          scrollController.dispose();
        });

        await tester.pumpWidget(
          createTestApp(
            child: AdaptiveLiquidGlassLayer(
              settings: defaultTestGlassSettings,
              child: GlassTextField.search(
                undoController: undoController,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.go,
                cursorOpacityAnimates: false,
                cursorColor: const Color(0xFF0A84FF),
                cursorWidth: 3.0,
                cursorHeight: 18.0,
                cursorRadius: const Radius.circular(4),
                showCursor: true,
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                selectAllOnFocus: true,
                enableInteractiveSelection: false,
                scrollController: scrollController,
                scrollPadding: const EdgeInsets.all(12),
                dragStartBehavior: DragStartBehavior.down,
                clipBehavior: Clip.none,
                restorationId: 'search_restore',
                stylusHandwritingEnabled: false,
                enableIMEPersonalizedLearning: false,
                spellCheckConfiguration:
                    const SpellCheckConfiguration.disabled(),
              ),
            ),
          ),
        );

        final cupertino =
            tester.widget<CupertinoTextField>(find.byType(CupertinoTextField));
        expect(cupertino.undoController, same(undoController));
        expect(cupertino.keyboardType, TextInputType.url);
        expect(cupertino.textInputAction, TextInputAction.go);
        expect(cupertino.cursorOpacityAnimates, isFalse);
        expect(cupertino.cursorColor, const Color(0xFF0A84FF));
        expect(cupertino.cursorWidth, 3.0);
        expect(cupertino.cursorHeight, 18.0);
        expect(cupertino.cursorRadius, const Radius.circular(4));
        expect(cupertino.showCursor, isTrue);
        expect(cupertino.textAlign, TextAlign.center);
        expect(cupertino.textDirection, TextDirection.ltr);
        expect(cupertino.selectAllOnFocus, isTrue);
        expect(cupertino.enableInteractiveSelection, isFalse);
        expect(cupertino.scrollController, same(scrollController));
        expect(cupertino.scrollPadding, const EdgeInsets.all(12));
        expect(cupertino.dragStartBehavior, DragStartBehavior.down);
        expect(cupertino.clipBehavior, Clip.none);
        expect(cupertino.restorationId, 'search_restore');
        expect(cupertino.stylusHandwritingEnabled, isFalse);
        expect(cupertino.enableIMEPersonalizedLearning, isFalse);
        expect(
          cupertino.spellCheckConfiguration,
          const SpellCheckConfiguration.disabled(),
        );
      },
    );

    testWidgets(
      'GlassTextArea forwards CupertinoTextField parameters including expands',
      (tester) async {
        final undoController = UndoHistoryController();
        final scrollController = ScrollController();
        addTearDown(() {
          undoController.dispose();
          scrollController.dispose();
        });

        await tester.pumpWidget(
          createTestApp(
            child: AdaptiveLiquidGlassLayer(
              settings: defaultTestGlassSettings,
              child: GlassTextArea(
                height: 150,
                minLines: null,
                maxLines: null,
                expands: true,
                maxLength: 200,
                maxLengthEnforcement:
                    MaxLengthEnforcement.truncateAfterCompositionEnds,
                undoController: undoController,
                scrollController: scrollController,
                cursorOpacityAnimates: false,
                cursorColor: const Color(0xFF34C759),
                cursorWidth: 2.5,
                textAlign: TextAlign.right,
                keyboardAppearance: Brightness.dark,
                selectAllOnFocus: true,
                stylusHandwritingEnabled: false,
                enableIMEPersonalizedLearning: false,
                restorationId: 'area_restore',
              ),
            ),
          ),
        );

        final cupertino =
            tester.widget<CupertinoTextField>(find.byType(CupertinoTextField));
        expect(cupertino.expands, isTrue);
        expect(cupertino.minLines, isNull);
        expect(cupertino.maxLines, isNull);
        expect(cupertino.maxLength, 200);
        expect(
          cupertino.maxLengthEnforcement,
          MaxLengthEnforcement.truncateAfterCompositionEnds,
        );
        expect(cupertino.undoController, same(undoController));
        expect(cupertino.scrollController, same(scrollController));
        expect(cupertino.cursorOpacityAnimates, isFalse);
        expect(cupertino.cursorColor, const Color(0xFF34C759));
        expect(cupertino.cursorWidth, 2.5);
        expect(cupertino.textAlign, TextAlign.right);
        expect(cupertino.keyboardAppearance, Brightness.dark);
        expect(cupertino.selectAllOnFocus, isTrue);
        expect(cupertino.stylusHandwritingEnabled, isFalse);
        expect(cupertino.enableIMEPersonalizedLearning, isFalse);
        expect(cupertino.restorationId, 'area_restore');
      },
    );

    testWidgets(
      'GlassPasswordField forwards CupertinoTextField parameters including obscuringCharacter',
      (tester) async {
        final undoController = UndoHistoryController();
        addTearDown(undoController.dispose);

        await tester.pumpWidget(
          createTestApp(
            child: AdaptiveLiquidGlassLayer(
              settings: defaultTestGlassSettings,
              child: GlassPasswordField(
                undoController: undoController,
                obscuringCharacter: '#',
                maxLength: 32,
                maxLengthEnforcement: MaxLengthEnforcement.enforced,
                cursorOpacityAnimates: false,
                cursorColor: const Color(0xFFFF3B30),
                cursorWidth: 3.0,
                textAlign: TextAlign.center,
                keyboardAppearance: Brightness.light,
                enableInteractiveSelection: false,
                restorationId: 'password_restore',
              ),
            ),
          ),
        );

        final cupertino =
            tester.widget<CupertinoTextField>(find.byType(CupertinoTextField));
        expect(cupertino.undoController, same(undoController));
        expect(cupertino.obscureText, isTrue);
        expect(cupertino.obscuringCharacter, '#');
        expect(cupertino.maxLength, 32);
        expect(cupertino.maxLengthEnforcement, MaxLengthEnforcement.enforced);
        expect(cupertino.cursorOpacityAnimates, isFalse);
        expect(cupertino.cursorColor, const Color(0xFFFF3B30));
        expect(cupertino.cursorWidth, 3.0);
        expect(cupertino.textAlign, TextAlign.center);
        expect(cupertino.keyboardAppearance, Brightness.light);
        expect(cupertino.enableInteractiveSelection, isFalse);
        expect(cupertino.restorationId, 'password_restore');
      },
    );

    testWidgets(
      'GlassSearchBar forwards CupertinoTextField parameters and honors custom onTapOutside',
      (tester) async {
        final undoController = UndoHistoryController();
        final scrollController = ScrollController();
        final focusNode = FocusNode();
        addTearDown(() {
          undoController.dispose();
          scrollController.dispose();
          focusNode.dispose();
        });

        var tapOutsideCalls = 0;
        var editingCompleteCalls = 0;
        final formatter = FilteringTextInputFormatter.digitsOnly;

        await tester.pumpWidget(
          createTestApp(
            child: AdaptiveLiquidGlassLayer(
              settings: defaultTestGlassSettings,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GlassSearchBar(
                    focusNode: focusNode,
                    undoController: undoController,
                    scrollController: scrollController,
                    showsCancelButton: true,
                    cancelButtonAlwaysVisible: true,
                    readOnly: true,
                    showCursor: true,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: [formatter],
                    autofillHints: const [AutofillHints.postalCode],
                    cursorOpacityAnimates: false,
                    cursorColor: const Color(0xFFAF52DE),
                    cursorWidth: 4.0,
                    cursorHeight: 16.0,
                    cursorRadius: const Radius.circular(3),
                    textAlign: TextAlign.end,
                    keyboardAppearance: Brightness.dark,
                    selectAllOnFocus: true,
                    restorationId: 'search_bar_restore',
                    stylusHandwritingEnabled: false,
                    enableIMEPersonalizedLearning: false,
                    onEditingComplete: () => editingCompleteCalls++,
                    onTapOutside: (_) => tapOutsideCalls++,
                  ),
                  const SizedBox(height: 60, child: Text('Outside Target')),
                ],
              ),
            ),
          ),
        );

        final cupertino =
            tester.widget<CupertinoTextField>(find.byType(CupertinoTextField));
        expect(cupertino.undoController, same(undoController));
        expect(cupertino.scrollController, same(scrollController));
        expect(cupertino.readOnly, isTrue);
        expect(cupertino.showCursor, isTrue);
        expect(cupertino.keyboardType, TextInputType.number);
        expect(cupertino.textInputAction, TextInputAction.done);
        expect(cupertino.textCapitalization, TextCapitalization.characters);
        expect(cupertino.inputFormatters, [formatter]);
        expect(cupertino.autofillHints, const [AutofillHints.postalCode]);
        expect(cupertino.cursorOpacityAnimates, isFalse);
        expect(cupertino.cursorColor, const Color(0xFFAF52DE));
        expect(cupertino.cursorWidth, 4.0);
        expect(cupertino.cursorHeight, 16.0);
        expect(cupertino.cursorRadius, const Radius.circular(3));
        expect(cupertino.textAlign, TextAlign.end);
        expect(cupertino.keyboardAppearance, Brightness.dark);
        expect(cupertino.selectAllOnFocus, isTrue);
        expect(cupertino.restorationId, 'search_bar_restore');
        expect(cupertino.stylusHandwritingEnabled, isFalse);
        expect(cupertino.enableIMEPersonalizedLearning, isFalse);

        cupertino.onEditingComplete!();
        expect(editingCompleteCalls, 1);

        // Focus field, then tap outside to trigger custom onTapOutside.
        focusNode.requestFocus();
        await tester.pump();
        await tester.tap(find.text('Outside Target'));
        await tester.pump();
        expect(tapOutsideCalls, 1);
      },
    );

    testWidgets(
      'GlassTabBar.searchable forwards GlassSearchBarConfig passthrough parameters',
      (tester) async {
        final undoController = UndoHistoryController();
        final scrollController = ScrollController();
        addTearDown(() {
          undoController.dispose();
          scrollController.dispose();
        });

        var editingCompleteCalls = 0;

        await tester.pumpWidget(
          CupertinoApp(
            home: GlassScaffold(
              body: const SizedBox.expand(),
              bottomBar: GlassTabBar.searchable(
                tabs: const [
                  GlassTab(label: 'Home', icon: Icon(CupertinoIcons.house)),
                  GlassTab(label: 'Library', icon: Icon(CupertinoIcons.book)),
                ],
                selectedIndex: 0,
                onTabSelected: (_) {},
                isSearchActive: true,
                searchConfig: GlassSearchBarConfig(
                  onSearchToggle: (_) {},
                  undoController: undoController,
                  scrollController: scrollController,
                  cursorOpacityAnimates: false,
                  cursorColor: const Color(0xFFFF9500),
                  cursorWidth: 3.0,
                  cursorHeight: 19.0,
                  cursorRadius: const Radius.circular(5),
                  showCursor: false,
                  readOnly: true,
                  textAlign: TextAlign.center,
                  textCapitalization: TextCapitalization.words,
                  keyboardAppearance: Brightness.dark,
                  selectAllOnFocus: true,
                  enableInteractiveSelection: false,
                  restorationId: 'tab_search_restore',
                  stylusHandwritingEnabled: false,
                  enableIMEPersonalizedLearning: false,
                  spellCheckConfiguration:
                      const SpellCheckConfiguration.disabled(),
                  onEditingComplete: () => editingCompleteCalls++,
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));

        final cupertino =
            tester.widget<CupertinoTextField>(find.byType(CupertinoTextField));
        expect(cupertino.undoController, same(undoController));
        expect(cupertino.scrollController, same(scrollController));
        expect(cupertino.cursorOpacityAnimates, isFalse);
        expect(cupertino.cursorColor, const Color(0xFFFF9500));
        expect(cupertino.cursorWidth, 3.0);
        expect(cupertino.cursorHeight, 19.0);
        expect(cupertino.cursorRadius, const Radius.circular(5));
        expect(cupertino.showCursor, isFalse);
        expect(cupertino.readOnly, isTrue);
        expect(cupertino.textAlign, TextAlign.center);
        expect(cupertino.textCapitalization, TextCapitalization.words);
        expect(cupertino.keyboardAppearance, Brightness.dark);
        expect(cupertino.selectAllOnFocus, isTrue);
        expect(cupertino.enableInteractiveSelection, isFalse);
        expect(cupertino.restorationId, 'tab_search_restore');
        expect(cupertino.stylusHandwritingEnabled, isFalse);
        expect(cupertino.enableIMEPersonalizedLearning, isFalse);
        expect(
          cupertino.spellCheckConfiguration,
          const SpellCheckConfiguration.disabled(),
        );

        cupertino.onEditingComplete!();
        expect(editingCompleteCalls, 1);
      },
    );

    testWidgets(
      'GlassTabBar.searchable in vertical Duo strip forwards GlassSearchBarConfig parameters',
      (tester) async {
        const dpr = 3.0;
        const size = Size(466, 678);
        tester.view
          ..devicePixelRatio = dpr
          ..physicalSize = size * dpr
          ..viewPadding =
              const FakeViewPadding(right: 84 * dpr, bottom: 34 * dpr)
          ..padding = const FakeViewPadding(right: 84 * dpr, bottom: 34 * dpr);
        addTearDown(tester.view.reset);

        final undoController = UndoHistoryController();
        final scrollController = ScrollController();
        addTearDown(() {
          undoController.dispose();
          scrollController.dispose();
        });

        await tester.pumpWidget(
          CupertinoApp(
            builder: (context, child) => GlassNavigationShell(child: child!),
            home: GlassScaffold(
              body: const SizedBox.expand(),
              bottomBar: GlassTabBar.searchable(
                tabs: const [
                  GlassTab(label: 'Home', icon: Icon(CupertinoIcons.house)),
                  GlassTab(label: 'Library', icon: Icon(CupertinoIcons.book)),
                ],
                selectedIndex: 0,
                onTabSelected: (_) {},
                isSearchActive: true,
                searchConfig: GlassSearchBarConfig(
                  onSearchToggle: (_) {},
                  undoController: undoController,
                  scrollController: scrollController,
                  cursorOpacityAnimates: false,
                  cursorColor: const Color(0xFF0A84FF),
                  cursorWidth: 3.5,
                  textAlign: TextAlign.end,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.send,
                  readOnly: true,
                  selectAllOnFocus: true,
                  restorationId: 'duo_search_restore',
                  stylusHandwritingEnabled: false,
                  enableIMEPersonalizedLearning: false,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final cupertino =
            tester.widget<CupertinoTextField>(find.byType(CupertinoTextField));
        expect(cupertino.undoController, same(undoController));
        expect(cupertino.scrollController, same(scrollController));
        expect(cupertino.cursorOpacityAnimates, isFalse);
        expect(cupertino.cursorColor, const Color(0xFF0A84FF));
        expect(cupertino.cursorWidth, 3.5);
        expect(cupertino.textAlign, TextAlign.end);
        expect(cupertino.keyboardType, TextInputType.emailAddress);
        expect(cupertino.textInputAction, TextInputAction.send);
        expect(cupertino.readOnly, isTrue);
        expect(cupertino.selectAllOnFocus, isTrue);
        expect(cupertino.restorationId, 'duo_search_restore');
        expect(cupertino.stylusHandwritingEnabled, isFalse);
        expect(cupertino.enableIMEPersonalizedLearning, isFalse);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });
}

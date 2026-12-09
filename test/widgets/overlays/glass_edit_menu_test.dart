import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() {
  Widget wrapApp(
    Widget child, {
    Size size = const Size(400, 800),
    EdgeInsets padding = EdgeInsets.zero,
    EdgeInsets viewInsets = EdgeInsets.zero,
    TextDirection textDirection = TextDirection.ltr,
    Brightness brightness = Brightness.light,
    bool reduceMotion = false,
    GlassThemeData? theme,
  }) {
    return MediaQuery(
      data: MediaQueryData(
        size: size,
        padding: padding,
        viewInsets: viewInsets,
        platformBrightness: brightness,
      ),
      child: Directionality(
        textDirection: textDirection,
        child: CupertinoApp(
          theme: CupertinoThemeData(brightness: brightness),
          builder: (context, appChild) => MediaQuery(
            data: MediaQueryData(
              size: size,
              padding: padding,
              viewInsets: viewInsets,
              platformBrightness: brightness,
            ),
            child: Directionality(
              textDirection: textDirection,
              child: GlassAccessibilityScope(
                reduceMotion: reduceMotion,
                child: GlassTheme(
                  data: theme ?? const GlassThemeData(),
                  child: appChild!,
                ),
              ),
            ),
          ),
          home: child,
        ),
      ),
    );
  }

  List<GlassEditMenuItem> sampleManyItems({
    void Function(String label)? onTap,
  }) =>
      [
        GlassEditMenuItem(
          label: 'Cut',
          type: ContextMenuButtonType.cut,
          icon: const Icon(CupertinoIcons.scissors, size: 18),
          onPressed: () => onTap?.call('Cut'),
        ),
        GlassEditMenuItem(
          label: 'Copy',
          type: ContextMenuButtonType.copy,
          icon: const Icon(CupertinoIcons.doc_on_doc, size: 18),
          onPressed: () => onTap?.call('Copy'),
        ),
        GlassEditMenuItem(
          label: 'Paste',
          type: ContextMenuButtonType.paste,
          icon: const Icon(CupertinoIcons.doc_on_clipboard, size: 18),
          onPressed: () => onTap?.call('Paste'),
        ),
        GlassEditMenuItem(
          label: 'Select All',
          type: ContextMenuButtonType.selectAll,
          icon: const Icon(CupertinoIcons.selection_pin_in_out, size: 18),
          onPressed: () => onTap?.call('Select All'),
        ),
        GlassEditMenuItem(
          label: 'Look Up',
          type: ContextMenuButtonType.lookUp,
          icon: const Icon(CupertinoIcons.book, size: 18),
          onPressed: () => onTap?.call('Look Up'),
        ),
        GlassEditMenuItem(
          label: 'Translate',
          icon: const Icon(CupertinoIcons.globe, size: 18),
          onPressed: () => onTap?.call('Translate'),
        ),
        GlassEditMenuItem(
          label: 'Share',
          type: ContextMenuButtonType.share,
          icon: const Icon(CupertinoIcons.share, size: 18),
          onPressed: () => onTap?.call('Share'),
        ),
        GlassEditMenuItem(
          label: 'Delete',
          type: ContextMenuButtonType.delete,
          icon: const Icon(CupertinoIcons.trash, size: 18),
          isDestructive: true,
          onPressed: () => onTap?.call('Delete'),
        ),
      ];

  group('GlassEditMenuItem', () {
    testWidgets('fromContextMenuButtonItem resolves standard labels and types',
        (tester) async {
      late List<GlassEditMenuItem> resolved;
      await tester.pumpWidget(
        wrapApp(
          Builder(
            builder: (context) {
              resolved = [
                for (final type in ContextMenuButtonType.values)
                  GlassEditMenuItem.fromContextMenuButtonItem(
                    context,
                    ContextMenuButtonItem(
                      type: type,
                      label: type == ContextMenuButtonType.custom
                          ? 'Custom'
                          : null,
                      onPressed: type == ContextMenuButtonType.liveTextInput
                          ? null
                          : () {},
                    ),
                  ),
              ];
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      final cut =
          resolved.firstWhere((e) => e.type == ContextMenuButtonType.cut);
      final delete =
          resolved.firstWhere((e) => e.type == ContextMenuButtonType.delete);
      final liveText = resolved
          .firstWhere((e) => e.type == ContextMenuButtonType.liveTextInput);
      final custom =
          resolved.firstWhere((e) => e.type == ContextMenuButtonType.custom);

      expect(cut.label, isNotEmpty);
      expect(cut.icon, isNotNull);
      expect(cut.isDestructive, isFalse);
      expect(cut.isInteractive, isTrue);

      expect(delete.isDestructive, isTrue);
      expect(liveText.isInteractive, isFalse);
      expect(custom.label, 'Custom');
      expect(custom.icon, isNull);
    });

    test('equality and hashCode', () {
      void cb() {}
      final a = GlassEditMenuItem(label: 'Copy', onPressed: cb);
      final b = GlassEditMenuItem(label: 'Copy', onPressed: cb);
      final c = GlassEditMenuItem(
        label: 'Delete',
        onPressed: cb,
        isDestructive: true,
      );
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
    });
  });

  group('GlassEditMenu layout & placement', () {
    testWidgets('empty items renders SizedBox.shrink with no glass surface',
        (tester) async {
      await tester.pumpWidget(
        wrapApp(
          const GlassEditMenu(
            anchors:
                TextSelectionToolbarAnchors(primaryAnchor: Offset(200, 300)),
            items: [],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AdaptiveGlass), findsNothing);
    });

    testWidgets('renders 44pt pill 15pt above primaryAnchor when space allows',
        (tester) async {
      await tester.pumpWidget(
        wrapApp(
          GlassEditMenu(
            anchors: const TextSelectionToolbarAnchors(
              primaryAnchor: Offset(200, 300),
              secondaryAnchor: Offset(200, 340),
            ),
            items: [
              GlassEditMenuItem(label: 'Cut', onPressed: () {}),
              GlassEditMenuItem(label: 'Copy', onPressed: () {}),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byType(AdaptiveGlass));
      expect(rect.height, closeTo(GlassEditMenu.kPillHeight, 0.5));
      expect(
          rect.bottom, closeTo(300 - GlassEditMenu.kDefaultVerticalGap, 0.5));
      expect(rect.center.dx, closeTo(200, 0.5));
    });

    testWidgets('auto-flips 15pt below secondaryAnchor near top safe area',
        (tester) async {
      await tester.pumpWidget(
        wrapApp(
          padding: const EdgeInsets.only(top: 50),
          GlassEditMenu(
            anchors: const TextSelectionToolbarAnchors(
              primaryAnchor: Offset(200, 70),
              secondaryAnchor: Offset(200, 100),
            ),
            items: [
              GlassEditMenuItem(label: 'Cut', onPressed: () {}),
              GlassEditMenuItem(label: 'Copy', onPressed: () {}),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byType(AdaptiveGlass));
      expect(rect.top, closeTo(100 + GlassEditMenu.kDefaultVerticalGap, 0.5));
    });

    testWidgets('clamps horizontally inside safe area edges', (tester) async {
      await tester.pumpWidget(
        wrapApp(
          size: const Size(360, 800),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          GlassEditMenu(
            anchors: const TextSelectionToolbarAnchors(
              primaryAnchor: Offset(5, 300),
            ),
            items: [
              GlassEditMenuItem(label: 'Cut', onPressed: () {}),
              GlassEditMenuItem(label: 'Copy', onPressed: () {}),
              GlassEditMenuItem(label: 'Paste', onPressed: () {}),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final leftRect = tester.getRect(find.byType(AdaptiveGlass));
      expect(
        leftRect.left,
        greaterThanOrEqualTo(12 + GlassEditMenu.kDefaultEdgePadding - 0.1),
      );

      await tester.pumpWidget(
        wrapApp(
          size: const Size(360, 800),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          GlassEditMenu(
            anchors: const TextSelectionToolbarAnchors(
              primaryAnchor: Offset(358, 300),
            ),
            items: [
              GlassEditMenuItem(label: 'Cut', onPressed: () {}),
              GlassEditMenuItem(label: 'Copy', onPressed: () {}),
              GlassEditMenuItem(label: 'Paste', onPressed: () {}),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final rightRect = tester.getRect(find.byType(AdaptiveGlass));
      expect(
        rightRect.right,
        lessThanOrEqualTo(360 - 12 - GlassEditMenu.kDefaultEdgePadding + 0.1),
      );
    });

    testWidgets('clamps above soft keyboard viewInsets', (tester) async {
      await tester.pumpWidget(
        wrapApp(
          size: const Size(400, 600),
          viewInsets: const EdgeInsets.only(bottom: 300),
          GlassEditMenu(
            anchors: const TextSelectionToolbarAnchors(
              primaryAnchor: Offset(200, 20),
              secondaryAnchor: Offset(200, 280),
            ),
            items: [
              GlassEditMenuItem(label: 'Copy', onPressed: () {}),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byType(AdaptiveGlass));
      expect(
        rect.bottom,
        lessThanOrEqualTo(600 - 300 - GlassEditMenu.kDefaultEdgePadding + 0.5),
      );
    });
  });

  group('GlassEditMenu interactions, overflow & pagination', () {
    testWidgets('tapping enabled item fires callback; disabled item does not',
        (tester) async {
      final tapped = <String>[];
      await tester.pumpWidget(
        wrapApp(
          GlassEditMenu(
            anchors: const TextSelectionToolbarAnchors(
              primaryAnchor: Offset(200, 300),
            ),
            maxWidth: 380,
            items: [
              GlassEditMenuItem(
                label: 'Copy',
                onPressed: () => tapped.add('Copy'),
              ),
              GlassEditMenuItem(
                label: 'Disabled',
                enabled: false,
                onPressed: () => tapped.add('Disabled'),
              ),
              const GlassEditMenuItem(
                label: 'Idle',
                onPressed: null,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Copy'));
      await tester.tap(find.text('Disabled'));
      await tester.tap(find.text('Idle'));
      await tester.pump();

      expect(tapped, ['Copy']);
    });

    testWidgets('destructive item renders with CupertinoColors.systemRed',
        (tester) async {
      await tester.pumpWidget(
        wrapApp(
          GlassEditMenu(
            anchors: const TextSelectionToolbarAnchors(
              primaryAnchor: Offset(200, 300),
            ),
            items: [
              GlassEditMenuItem(
                label: 'Delete',
                isDestructive: true,
                onPressed: () {},
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final text = tester.widget<Text>(find.text('Delete'));
      expect(text.style?.color, CupertinoColors.systemRed.color);
    });

    testWidgets('buttonItems constructor resolves items and appends extraItems',
        (tester) async {
      var extraTapped = false;
      await tester.pumpWidget(
        wrapApp(
          GlassEditMenu.buttonItems(
            anchors: const TextSelectionToolbarAnchors(
              primaryAnchor: Offset(200, 300),
            ),
            buttonItems: [
              ContextMenuButtonItem(
                type: ContextMenuButtonType.copy,
                onPressed: () {},
              ),
            ],
            extraItems: [
              GlassEditMenuItem(
                label: 'Highlight',
                onPressed: () => extraTapped = true,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Copy'), findsOneWidget);
      expect(find.text('Highlight'), findsOneWidget);
      await tester.tap(find.text('Highlight'));
      expect(extraTapped, isTrue);
    });

    testWidgets(
        'overflow menu mode morphs pill to trailing-aligned 250pt vertical menu and collapses on Escape',
        (tester) async {
      final tapped = <String>[];
      var dismissed = false;
      await tester.pumpWidget(
        wrapApp(
          GlassEditMenu(
            anchors: const TextSelectionToolbarAnchors(
              primaryAnchor: Offset(200, 400),
            ),
            maxWidth: 260,
            items: sampleManyItems(onTap: tapped.add),
            onDismiss: () => dismissed = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Resting pill shows overflow chevron and has 44pt height.
      expect(find.byIcon(CupertinoIcons.chevron_right), findsOneWidget);
      final restingRect = tester.getRect(find.byType(AdaptiveGlass));
      expect(
        restingRect.height,
        closeTo(GlassEditMenu.kPillHeight, 0.5),
      );

      // Tap overflow chevron to morph into 250pt vertical menu pinned to pill's trailing edge.
      await tester.tap(find.byIcon(CupertinoIcons.chevron_right));
      await tester.pumpAndSettle();

      final expandedRect = tester.getRect(find.byType(AdaptiveGlass));
      expect(expandedRect.width, closeTo(GlassEditMenu.kDefaultMenuWidth, 0.5));
      expect(expandedRect.height, greaterThan(GlassEditMenu.kPillHeight * 2));
      expect(expandedRect.right, closeTo(restingRect.right, 1.0));

      // All actions render as clean vertical rows.
      expect(find.text('Cut'), findsOneWidget);
      expect(find.text('Copy'), findsOneWidget);
      expect(find.text('Paste'), findsOneWidget);
      expect(find.text('Translate'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);

      await tester.tap(find.text('Translate'));
      expect(tapped, ['Translate']);

      // First Escape collapses back to pill (does not call onDismiss).
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(dismissed, isFalse);
      expect(
        tester.getSize(find.byType(AdaptiveGlass)).height,
        closeTo(GlassEditMenu.kPillHeight, 0.5),
      );

      // Second Escape invokes onDismiss.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(dismissed, isTrue);
    });

    testWidgets(
        'expanding and collapsing a wide (>250pt) pill never triggers RenderFlex overflow across intermediate frames',
        (tester) async {
      await tester.pumpWidget(
        wrapApp(
          size: const Size(402, 874),
          GlassEditMenu(
            anchors: const TextSelectionToolbarAnchors(
              primaryAnchor: Offset(201, 560),
            ),
            items: sampleManyItems(onTap: (_) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Confirm pill is wider than the 250 pt vertical menu so morph shrinks width.
      final pillWidth = tester.getRect(find.byType(AdaptiveGlass)).width;
      expect(pillWidth, greaterThan(GlassEditMenu.kDefaultMenuWidth));

      // Tap trailing `>` and step frame-by-frame through expand (0 -> 1).
      await tester.tap(find.byIcon(CupertinoIcons.chevron_right));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(tester.takeException(), isNull);

      // Press Escape and step frame-by-frame through collapse (1 -> 0).
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('paginate mode cycles forward and backward across pages',
        (tester) async {
      final tapped = <String>[];
      await tester.pumpWidget(
        wrapApp(
          GlassEditMenu(
            anchors: const TextSelectionToolbarAnchors(
              primaryAnchor: Offset(200, 300),
            ),
            maxWidth: 220,
            overflowMode: GlassEditMenuOverflowMode.paginate,
            items: sampleManyItems(onTap: tapped.add),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Page 1: trailing Next chevron only.
      expect(find.byIcon(CupertinoIcons.chevron_left), findsNothing);
      expect(find.byIcon(CupertinoIcons.chevron_right), findsOneWidget);
      expect(find.text('Cut'), findsOneWidget);
      expect(find.text('Delete'), findsNothing);

      // Advance until Delete appears.
      var taps = 0;
      while (find.text('Delete').evaluate().isEmpty && taps < 6) {
        await tester.tap(find.byIcon(CupertinoIcons.chevron_right));
        await tester.pumpAndSettle();
        taps++;
      }
      expect(find.text('Delete'), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.chevron_left), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.chevron_right), findsNothing);

      await tester.tap(find.text('Delete'));
      expect(tapped, ['Delete']);

      // Rewind to page 1.
      while (find.byIcon(CupertinoIcons.chevron_left).evaluate().isNotEmpty) {
        await tester.tap(find.byIcon(CupertinoIcons.chevron_left));
        await tester.pumpAndSettle();
      }
      expect(find.text('Cut'), findsOneWidget);
    });

    testWidgets('mirrors chevrons in RTL', (tester) async {
      await tester.pumpWidget(
        wrapApp(
          textDirection: TextDirection.rtl,
          GlassEditMenu(
            anchors: const TextSelectionToolbarAnchors(
              primaryAnchor: Offset(200, 300),
            ),
            maxWidth: 220,
            overflowMode: GlassEditMenuOverflowMode.paginate,
            items: sampleManyItems(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // In RTL, trailing "Next" uses chevron_left.
      expect(find.byIcon(CupertinoIcons.chevron_left), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.chevron_right), findsNothing);

      await tester.tap(find.byIcon(CupertinoIcons.chevron_left));
      await tester.pumpAndSettle();
      // Leading "Previous" uses chevron_right.
      expect(find.byIcon(CupertinoIcons.chevron_right), findsOneWidget);
    });

    testWidgets(
        'reduceMotion snaps open and expand without lingering animation',
        (tester) async {
      await tester.pumpWidget(
        wrapApp(
          reduceMotion: true,
          GlassEditMenu(
            anchors: const TextSelectionToolbarAnchors(
              primaryAnchor: Offset(200, 400),
            ),
            maxWidth: 220,
            items: sampleManyItems(),
          ),
        ),
      );
      await tester.pump();
      expect(
        tester.getSize(find.byType(AdaptiveGlass)).height,
        closeTo(GlassEditMenu.kPillHeight, 0.5),
      );

      await tester.tap(find.byIcon(CupertinoIcons.chevron_right));
      await tester.pump();
      expect(
        tester.getSize(find.byType(AdaptiveGlass)).width,
        closeTo(GlassEditMenu.kDefaultMenuWidth, 0.5),
      );
    });

    testWidgets('renders cleanly across quality tiers and dark theme',
        (tester) async {
      for (final quality in GlassQuality.values) {
        await tester.pumpWidget(
          wrapApp(
            brightness: Brightness.dark,
            theme: const GlassThemeData.ios26(),
            GlassEditMenu(
              quality: quality,
              anchors: const TextSelectionToolbarAnchors(
                primaryAnchor: Offset(200, 300),
              ),
              items: [
                GlassEditMenuItem(label: 'Cut', onPressed: () {}),
                GlassEditMenuItem(label: 'Copy', onPressed: () {}),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(AdaptiveGlass), findsOneWidget);
      }
    });

    testWidgets('exposes single-node button semantics and keyboard activation',
        (tester) async {
      var activated = false;
      await tester.pumpWidget(
        wrapApp(
          GlassEditMenu(
            semanticLabel: 'Formatting bar',
            anchors: const TextSelectionToolbarAnchors(
              primaryAnchor: Offset(200, 300),
            ),
            items: [
              GlassEditMenuItem(
                label: 'Bold',
                semanticLabel: 'Toggle bold',
                onPressed: () => activated = true,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Formatting bar',
        ),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.properties.button == true &&
              w.properties.label == 'Toggle bold',
        ),
        findsOneWidget,
      );

      // Focus button via Tab and activate with Enter.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(activated, isTrue);
    });

    testWidgets(
        'horizontal finger-scrub glides across pill items and activates on release',
        (tester) async {
      final tapped = <String>[];
      await tester.pumpWidget(
        wrapApp(
          GlassEditMenu(
            anchors: const TextSelectionToolbarAnchors(
              primaryAnchor: Offset(200, 300),
            ),
            items: [
              GlassEditMenuItem(
                label: 'Cut',
                onPressed: () => tapped.add('Cut'),
              ),
              GlassEditMenuItem(
                label: 'Copy',
                onPressed: () => tapped.add('Copy'),
              ),
              GlassEditMenuItem(
                label: 'Paste',
                onPressed: () => tapped.add('Paste'),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final cutCenter = tester.getCenter(find.text('Cut'));
      final pasteCenter = tester.getCenter(find.text('Paste'));
      final gesture = await tester.startGesture(cutCenter);
      await tester.pump();
      await gesture.moveTo(pasteCenter);
      await tester.pumpAndSettle();
      // Sliding rounded highlight capsule should be mounted while scrubbing.
      expect(find.byType(AnimatedPositioned), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();

      expect(tapped, ['Paste']);
    });

    testWidgets('horizontal finger-scrub respects RTL slot mirroring',
        (tester) async {
      final tapped = <String>[];
      await tester.pumpWidget(
        wrapApp(
          textDirection: TextDirection.rtl,
          GlassEditMenu(
            anchors: const TextSelectionToolbarAnchors(
              primaryAnchor: Offset(200, 300),
            ),
            items: [
              GlassEditMenuItem(
                label: 'Cut',
                onPressed: () => tapped.add('Cut'),
              ),
              GlassEditMenuItem(
                label: 'Copy',
                onPressed: () => tapped.add('Copy'),
              ),
              GlassEditMenuItem(
                label: 'Paste',
                onPressed: () => tapped.add('Paste'),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final cutCenter = tester.getCenter(find.text('Cut'));
      final pasteCenter = tester.getCenter(find.text('Paste'));
      // In RTL, Cut is to the right of Paste.
      expect(cutCenter.dx, greaterThan(pasteCenter.dx));

      final gesture = await tester.startGesture(cutCenter);
      await tester.pump();
      await gesture.moveTo(pasteCenter);
      await tester.pumpAndSettle();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(tapped, ['Paste']);
    });

    testWidgets('dragging vertically away from pill cancels without firing',
        (tester) async {
      final tapped = <String>[];
      await tester.pumpWidget(
        wrapApp(
          GlassEditMenu(
            anchors: const TextSelectionToolbarAnchors(
              primaryAnchor: Offset(200, 300),
            ),
            items: [
              GlassEditMenuItem(
                label: 'Cut',
                onPressed: () => tapped.add('Cut'),
              ),
              GlassEditMenuItem(
                label: 'Copy',
                onPressed: () => tapped.add('Copy'),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final cutCenter = tester.getCenter(find.text('Cut'));
      final copyCenter = tester.getCenter(find.text('Copy'));
      final gesture = await tester.startGesture(cutCenter);
      await tester.pump();
      await gesture.moveTo(copyCenter);
      await tester.pump();
      // Pull far below the pill (> 28pt slop).
      await gesture.moveTo(copyCenter + const Offset(0, 120));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(tapped, isEmpty);
    });
  });

  group('Input widget & SelectionArea integration', () {
    testWidgets(
        'GlassTextField defaults to GlassEditMenu.adaptiveBuilder and honours overrides',
        (tester) async {
      await tester.pumpWidget(
        wrapApp(
          const Center(child: GlassTextField(placeholder: 'Default')),
        ),
      );
      var field = tester.widget<CupertinoTextField>(
        find.byType(CupertinoTextField),
      );
      expect(field.contextMenuBuilder, equals(GlassEditMenu.adaptiveBuilder));

      await tester.pumpWidget(
        wrapApp(
          const Center(
            child: GlassTextField(
              placeholder: 'Disabled',
              contextMenuBuilder: null,
            ),
          ),
        ),
      );
      field = tester.widget<CupertinoTextField>(
        find.byType(CupertinoTextField),
      );
      expect(field.contextMenuBuilder, isNull);
    });

    testWidgets(
        'GlassTextArea, GlassPasswordField, and GlassSearchBar forward contextMenuBuilder',
        (tester) async {
      await tester.pumpWidget(
        wrapApp(
          const Column(
            children: [
              GlassTextArea(contextMenuBuilder: GlassEditMenu.builder),
              GlassPasswordField(contextMenuBuilder: GlassEditMenu.builder),
              GlassSearchBar(contextMenuBuilder: GlassEditMenu.builder),
            ],
          ),
        ),
      );

      final fields = tester
          .widgetList<CupertinoTextField>(find.byType(CupertinoTextField))
          .toList();
      expect(fields, hasLength(3));
      for (final field in fields) {
        expect(field.contextMenuBuilder, equals(GlassEditMenu.builder));
      }
    });

    testWidgets(
        'GlassTextField with GlassEditMenu.builder keeps focus when tapping toolbar actions despite default onTapOutside',
        (tester) async {
      final controller = TextEditingController(text: 'Hello Liquid Glass');
      final focusNode = FocusNode();
      addTearDown(() {
        controller.dispose();
        focusNode.dispose();
      });

      await tester.pumpWidget(
        wrapApp(
          Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: GlassTextField(
                controller: controller,
                focusNode: focusNode,
                contextMenuBuilder: GlassEditMenu.builder,
              ),
            ),
          ),
        ),
      );

      // Focus field, select "Hello", and show toolbar.
      await tester.tap(find.byType(CupertinoTextField));
      await tester.pump();
      expect(focusNode.hasFocus, isTrue);

      final editableState =
          tester.state<EditableTextState>(find.byType(EditableText));
      controller.selection =
          const TextSelection(baseOffset: 0, extentOffset: 5);
      editableState.showToolbar();
      await tester.pumpAndSettle();

      expect(find.byType(GlassEditMenu), findsOneWidget);

      // In test font (Ahem), "Select All" may be behind the overflow chevron.
      // Expanding the overflow menu and tapping Select All must NOT trigger
      // GlassTextField's onTapOutside unfocus — TextFieldTapRegion keeps the
      // field focused across both pill and expanded vertical menu taps.
      if (find.text('Select All').evaluate().isEmpty) {
        await tester.tap(find.byIcon(CupertinoIcons.chevron_right));
        await tester.pumpAndSettle();
        expect(focusNode.hasFocus, isTrue);
      }
      expect(find.text('Select All'), findsOneWidget);

      await tester.tap(find.text('Select All'));
      await tester.pumpAndSettle();

      expect(focusNode.hasFocus, isTrue);
      expect(
        controller.selection,
        const TextSelection(baseOffset: 0, extentOffset: 18),
      );
    });

    testWidgets(
        'SelectableRegion integrates with GlassEditMenu.selectableRegionBuilder',
        (tester) async {
      await tester.pumpWidget(
        wrapApp(
          Center(
            child: SelectableRegion(
              selectionControls: cupertinoTextSelectionHandleControls,
              contextMenuBuilder: GlassEditMenu.selectableRegionBuilder,
              child: const Text('Selectable liquid glass paragraph'),
            ),
          ),
        ),
      );

      final region =
          tester.widget<SelectableRegion>(find.byType(SelectableRegion));
      expect(
        region.contextMenuBuilder,
        equals(GlassEditMenu.selectableRegionBuilder),
      );
    });
  });
}

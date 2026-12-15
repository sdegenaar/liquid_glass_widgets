import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

const _fiveColors = <GlassPaletteOption<Color>>[
  GlassPaletteOption.color(
    value: CupertinoColors.systemRed,
    color: CupertinoColors.systemRed,
    semanticLabel: 'Red',
  ),
  GlassPaletteOption.color(
    value: CupertinoColors.systemOrange,
    color: CupertinoColors.systemOrange,
    semanticLabel: 'Orange',
  ),
  GlassPaletteOption.color(
    value: CupertinoColors.systemYellow,
    color: CupertinoColors.systemYellow,
    semanticLabel: 'Yellow',
  ),
  GlassPaletteOption.color(
    value: CupertinoColors.systemGreen,
    color: CupertinoColors.systemGreen,
    semanticLabel: 'Green',
  ),
  GlassPaletteOption.color(
    value: CupertinoColors.systemBlue,
    color: CupertinoColors.systemBlue,
    semanticLabel: 'Blue',
  ),
];

const _fourIcons = <GlassPaletteOption<String>>[
  GlassPaletteOption.icon(
    value: 'left',
    icon: CupertinoIcons.text_alignleft,
    semanticLabel: 'Align Left',
  ),
  GlassPaletteOption.icon(
    value: 'center',
    icon: CupertinoIcons.text_aligncenter,
    semanticLabel: 'Align Center',
  ),
  GlassPaletteOption.icon(
    value: 'right',
    icon: CupertinoIcons.text_alignright,
    semanticLabel: 'Align Right',
  ),
  GlassPaletteOption.icon(
    value: 'justify',
    icon: CupertinoIcons.text_justify,
    semanticLabel: 'Justify',
  ),
];

void main() {
  group('GlassPalettePicker preferredSize & options', () {
    test('reports 54 pt untitled and 82 pt titled height (iOS 27 parity)', () {
      const untitled = GlassPalettePicker<Color>(
        options: _fiveColors,
        value: CupertinoColors.systemRed,
        onChanged: null,
      );
      expect(untitled.preferredSize.height, 54.0);

      const titled = GlassPalettePicker<Color>(
        title: 'Tag Color',
        options: _fiveColors,
        value: CupertinoColors.systemRed,
        onChanged: null,
      );
      expect(titled.preferredSize.height, 82.0);

      const wrapped = GlassPalettePicker<Color>(
        title: 'Tag Color',
        wrap: true,
        crossAxisCount: 3,
        options: _fiveColors,
        value: CupertinoColors.systemRed,
        onChanged: null,
      );
      expect(wrapped.preferredSize.height, 28.0 + 2 * 54.0);
    });

    testWidgets('empty options renders SizedBox.shrink without throwing',
        (tester) async {
      await tester.pumpWidget(
        const CupertinoApp(
          home: Center(
            child: GlassPalettePicker<int>(
              options: [],
              value: null,
              onChanged: null,
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('GlassPalettePicker standalone style adaptation', () {
    testWidgets(
      'automatic style falls back to GlassSegmentedControl outside a menu',
      (tester) async {
        String selected = 'left';
        await tester.pumpWidget(
          CupertinoApp(
            home: StatefulBuilder(
              builder: (context, setState) => Center(
                child: SizedBox(
                  width: 300,
                  child: GlassPalettePicker<String>(
                    title: 'Alignment',
                    value: selected,
                    onChanged: (v) => setState(() => selected = v),
                    options: _fourIcons,
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.byType(GlassSegmentedControl), findsOneWidget);
        expect(find.text('Alignment'), findsOneWidget);

        await tester.tap(find.byIcon(CupertinoIcons.text_aligncenter));
        await tester.pumpAndSettle();
        expect(selected, 'center');
      },
    );

    testWidgets(
      'explicit GlassPaletteStyle.palette renders horizontal swatch row with '
      'zero BackdropFilters and supports horizontal scrolling for >5 items',
      (tester) async {
        Color selected = CupertinoColors.systemRed;
        final eightColors = [
          ..._fiveColors,
          const GlassPaletteOption.color(
            value: CupertinoColors.systemIndigo,
            color: CupertinoColors.systemIndigo,
            semanticLabel: 'Indigo',
          ),
          const GlassPaletteOption.color(
            value: CupertinoColors.systemPurple,
            color: CupertinoColors.systemPurple,
            semanticLabel: 'Purple',
          ),
          const GlassPaletteOption.color(
            value: Color(0xFFFFFFFF),
            color: Color(0xFFFFFFFF),
            semanticLabel: 'White',
          ),
        ];

        await tester.pumpWidget(
          CupertinoApp(
            home: StatefulBuilder(
              builder: (context, setState) => Center(
                child: SizedBox(
                  width: 226,
                  child: GlassPalettePicker<Color>(
                    style: GlassPaletteStyle.palette,
                    value: selected,
                    onChanged: (c) => setState(() => selected = c),
                    options: eightColors,
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.byType(GlassSegmentedControl), findsNothing);
        expect(find.byType(BackdropFilter), findsNothing);
        expect(find.byType(SingleChildScrollView), findsOneWidget);

        await tester.tap(find.bySemanticsLabel('Green'));
        await tester.pump();
        expect(selected, CupertinoColors.systemGreen);
      },
    );

    testWidgets('wrap: true lays out multi-row grid cleanly', (tester) async {
      Color selected = CupertinoColors.systemRed;
      await tester.pumpWidget(
        CupertinoApp(
          home: StatefulBuilder(
            builder: (context, setState) => Center(
              child: SizedBox(
                width: 200,
                child: GlassPalettePicker<Color>(
                  style: GlassPaletteStyle.palette,
                  wrap: true,
                  crossAxisCount: 3,
                  value: selected,
                  onChanged: (c) => setState(() => selected = c),
                  options: _fiveColors,
                ),
              ),
            ),
          ),
        ),
      );

      final redCenter = tester.getCenter(find.bySemanticsLabel('Red'));
      final greenCenter = tester.getCenter(find.bySemanticsLabel('Green'));
      expect(greenCenter.dy, greaterThan(redCenter.dy));

      await tester.tap(find.bySemanticsLabel('Blue'));
      await tester.pump();
      expect(selected, CupertinoColors.systemBlue);
    });

    testWidgets('GlassPaletteOption.custom renders custom builder cells',
        (tester) async {
      int selected = 1;
      await tester.pumpWidget(
        CupertinoApp(
          home: StatefulBuilder(
            builder: (context, setState) => Center(
              child: SizedBox(
                width: 240,
                child: GlassPalettePicker<int>(
                  style: GlassPaletteStyle.palette,
                  value: selected,
                  onChanged: (v) => setState(() => selected = v),
                  options: [
                    GlassPaletteOption.custom(
                      value: 1,
                      semanticLabel: 'One',
                      builder: (context, isSelected) =>
                          Text(isSelected ? '[1]' : '1'),
                    ),
                    GlassPaletteOption.custom(
                      value: 2,
                      semanticLabel: 'Two',
                      builder: (context, isSelected) =>
                          Text(isSelected ? '[2]' : '2'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('[1]'), findsOneWidget);
      await tester.tap(find.text('2'));
      await tester.pump();
      expect(selected, 2);
      expect(find.text('[2]'), findsOneWidget);
    });
  });

  group('GlassPalettePicker inside GlassMenu', () {
    testWidgets(
      'renders inline palette inside GlassMenu, fires onChanged exactly once '
      'on tap, and closes menu when closeMenuOnSelect is true',
      (tester) async {
        final selections = <Color>[];
        Color current = CupertinoColors.systemRed;
        final controller = GlassMenuController();

        await tester.pumpWidget(
          CupertinoApp(
            home: StatefulBuilder(
              builder: (context, setState) => Center(
                child: GlassMenu(
                  controller: controller,
                  trigger: const Text('Open Menu'),
                  items: [
                    GlassPalettePicker<Color>(
                      title: 'Tag Color',
                      value: current,
                      onChanged: (c) {
                        selections.add(c);
                        setState(() => current = c);
                      },
                      options: _fiveColors,
                    ),
                    GlassMenuItem(
                      title: 'Rename',
                      icon: const Icon(CupertinoIcons.pencil),
                      onTap: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        controller.open();
        await tester.pumpAndSettle();

        expect(find.text('Tag Color'), findsOneWidget);
        expect(find.byType(GlassSegmentedControl), findsNothing);
        // Zero nested BackdropFilters inside GlassPalettePicker.
        expect(
          find.descendant(
            of: find.byType(GlassPalettePicker<Color>),
            matching: find.byType(BackdropFilter),
          ),
          findsNothing,
        );

        await tester.tap(find.bySemanticsLabel('Blue').last);
        await tester.pumpAndSettle();

        expect(selections, [CupertinoColors.systemBlue]);
        expect(controller.isOpen, isFalse);
      },
    );

    testWidgets(
      'closeMenuOnSelect: false keeps GlassMenu open for live preview',
      (tester) async {
        final selections = <String>[];
        String alignment = 'left';
        final controller = GlassMenuController();

        await tester.pumpWidget(
          CupertinoApp(
            home: StatefulBuilder(
              builder: (context, setState) => Center(
                child: GlassMenu(
                  controller: controller,
                  trigger: const Text('Open'),
                  items: [
                    GlassPalettePicker<String>(
                      title: 'Alignment',
                      closeMenuOnSelect: false,
                      value: alignment,
                      onChanged: (v) {
                        selections.add(v);
                        setState(() => alignment = v);
                      },
                      options: _fourIcons,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        controller.open();
        await tester.pumpAndSettle();

        await tester.tap(find.bySemanticsLabel('Align Right').last);
        await tester.pumpAndSettle();

        expect(selections, ['right']);
        expect(controller.isOpen, isTrue);

        controller.close();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'continuous glideTo / endGlide scrubs across palette swatches and '
      'commits the hovered option on release',
      (tester) async {
        final selections = <Color>[];
        final controller = GlassMenuController();

        await tester.pumpWidget(
          CupertinoApp(
            home: Center(
              child: GlassMenu(
                controller: controller,
                trigger: const Text('Trigger'),
                items: [
                  GlassPalettePicker<Color>(
                    value: CupertinoColors.systemRed,
                    onChanged: selections.add,
                    options: _fiveColors,
                  ),
                  GlassMenuItem(
                    title: 'Other',
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ),
        );

        controller.open();
        await tester.pumpAndSettle();

        final orangePos =
            tester.getCenter(find.bySemanticsLabel('Orange').last);
        final greenPos = tester.getCenter(find.bySemanticsLabel('Green').last);

        controller.glideTo(orangePos);
        await tester.pump();
        controller.glideTo(greenPos);
        await tester.pump();
        final committed = controller.endGlide();
        await tester.pumpAndSettle();

        expect(committed, isTrue);
        expect(selections, [CupertinoColors.systemGreen]);
        expect(controller.isOpen, isFalse);
      },
    );
  });

  group('GlassPalettePicker inside GlassContextMenu', () {
    testWidgets('renders inline palette inside GlassContextMenu and selects',
        (tester) async {
      final selections = <Color>[];

      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: GlassContextMenu(
              actions: [
                GlassPalettePicker<Color>(
                  title: 'Tag Color',
                  value: CupertinoColors.systemRed,
                  onChanged: selections.add,
                  options: _fiveColors,
                ),
                GlassContextMenuAction(
                  onPressed: () {},
                  child: const Text('Copy'),
                ),
              ],
              child: const SizedBox(
                width: 160,
                height: 60,
                child: Center(child: Text('Hold Me')),
              ),
            ),
          ),
        ),
      );

      // Long-press to open context menu.
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Hold Me')),
      );
      await tester.pump(const Duration(milliseconds: 900));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.text('Tag Color'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Yellow').last);
      await tester.pumpAndSettle();

      expect(selections, [CupertinoColors.systemYellow]);
    });
  });

  group('Accessibility, RTL, disabled states & dark mode', () {
    testWidgets('disabled options and disabled picker ignore taps',
        (tester) async {
      final selections = <int>[];
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: SizedBox(
              width: 240,
              child: GlassPalettePicker<int>(
                style: GlassPaletteStyle.palette,
                value: 0,
                onChanged: selections.add,
                options: const [
                  GlassPaletteOption.icon(
                    value: 0,
                    icon: CupertinoIcons.star,
                    semanticLabel: 'Enabled',
                  ),
                  GlassPaletteOption.icon(
                    value: 1,
                    icon: CupertinoIcons.heart,
                    semanticLabel: 'Disabled',
                    enabled: false,
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.bySemanticsLabel('Disabled'));
      await tester.pump();
      expect(selections, isEmpty);

      await tester.tap(find.bySemanticsLabel('Enabled'));
      await tester.pump();
      expect(selections, [0]);
    });

    testWidgets('mirrors option order in RTL directionality', (tester) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Center(
              child: SizedBox(
                width: 250,
                child: GlassPalettePicker<Color>(
                  style: GlassPaletteStyle.palette,
                  value: CupertinoColors.systemRed,
                  onChanged: (_) {},
                  options: _fiveColors,
                ),
              ),
            ),
          ),
        ),
      );

      final redX = tester.getCenter(find.bySemanticsLabel('Red')).dx;
      final blueX = tester.getCenter(find.bySemanticsLabel('Blue')).dx;
      expect(redX, greaterThan(blueX));
    });

    testWidgets(
        'supports keyboard Enter activation and dark mode translucent swatch',
        (tester) async {
      final selections = <Color>[];
      await tester.pumpWidget(
        CupertinoApp(
          theme: const CupertinoThemeData(brightness: Brightness.dark),
          home: Center(
            child: SizedBox(
              width: 220,
              child: GlassPalettePicker<Color>(
                style: GlassPaletteStyle.palette,
                value: null,
                onChanged: selections.add,
                options: const [
                  GlassPaletteOption.color(
                    value: Color(0x80FF3B30),
                    color: Color(0x80FF3B30),
                    semanticLabel: 'Translucent Red',
                  ),
                  GlassPaletteOption.color(
                    value: Color(0xFF000000),
                    color: Color(0xFF000000),
                    semanticLabel: 'Black',
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // Tab to first focusable option, ArrowRight to second, ArrowLeft back,
      // and press Enter.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(selections, [const Color(0xFF000000)]);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(selections, [const Color(0xFF000000), const Color(0x80FF3B30)]);
    });
  });
}

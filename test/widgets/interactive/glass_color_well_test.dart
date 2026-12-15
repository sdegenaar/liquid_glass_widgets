import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() {
  group('GlassColorWell geometry & surfaceStyle adaptation', () {
    testWidgets(
      'renders 28 pt chromatic well inside 44 pt circular AdaptiveGlass platter '
      'under default GlassSurfaceStyle.glass',
      (tester) async {
        await tester.pumpWidget(
          const CupertinoApp(
            home: Center(
              child: GlassColorWell(
                color: CupertinoColors.systemBlue,
              ),
            ),
          ),
        );

        final wellSize = tester.getSize(find.byType(GlassColorWell));
        expect(wellSize.width, greaterThanOrEqualTo(44.0));
        expect(wellSize.height, greaterThanOrEqualTo(44.0));
        expect(find.byType(AdaptiveGlass), findsOneWidget);
      },
    );

    testWidgets(
      'inherits GlassSurfaceStyle.solid via InheritedGlassSurfaceStyle and '
      'omits AdaptiveGlass platter (zero shader cost)',
      (tester) async {
        await tester.pumpWidget(
          const CupertinoApp(
            home: Center(
              child: InheritedGlassSurfaceStyle(
                surfaceStyle: GlassSurfaceStyle.solid,
                child: GlassColorWell(
                  color: CupertinoColors.systemGreen,
                ),
              ),
            ),
          ),
        );

        expect(find.byType(AdaptiveGlass), findsNothing);
        final wellSize = tester.getSize(find.byType(GlassColorWell));
        expect(wellSize.width, greaterThanOrEqualTo(44.0));
        expect(wellSize.height, greaterThanOrEqualTo(44.0));
      },
    );

    testWidgets('explicit showGlassPlatter overrides surfaceStyle',
        (tester) async {
      await tester.pumpWidget(
        const CupertinoApp(
          home: Center(
            child: GlassColorWell(
              color: CupertinoColors.systemOrange,
              showGlassPlatter: false,
            ),
          ),
        ),
      );
      expect(find.byType(AdaptiveGlass), findsNothing);

      await tester.pumpWidget(
        const CupertinoApp(
          home: Center(
            child: InheritedGlassSurfaceStyle(
              surfaceStyle: GlassSurfaceStyle.solid,
              child: GlassColorWell(
                color: CupertinoColors.systemOrange,
                showGlassPlatter: true,
              ),
            ),
          ),
        ),
      );
      expect(find.byType(AdaptiveGlass), findsOneWidget);
    });
  });

  group('GlassColorWell interaction & arrowed GlassPopover pairing', () {
    testWidgets('onPressed fires when enabled and is ignored when disabled',
        (tester) async {
      int taps = 0;

      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: GlassColorWell(
              color: CupertinoColors.systemPink,
              onPressed: () => taps++,
            ),
          ),
        ),
      );

      await tester.tap(find.byType(GlassColorWell));
      await tester.pump();
      expect(taps, 1);

      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: GlassColorWell(
              color: CupertinoColors.systemPink,
              enabled: false,
              onPressed: () => taps++,
            ),
          ),
        ),
      );

      await tester.tap(find.byType(GlassColorWell));
      await tester.pump();
      expect(taps, 1);
    });

    testWidgets(
      'popoverBuilder pairs with arrowed GlassPopover(showArrow: true) and '
      'updates color via GlassPalettePicker',
      (tester) async {
        Color selected = CupertinoColors.systemBlue;
        int openCount = 0;
        int closeCount = 0;
        final controller = GlassPopoverController();

        await tester.pumpWidget(
          CupertinoApp(
            home: StatefulBuilder(
              builder: (context, setState) => Center(
                child: GlassColorWell(
                  color: selected,
                  popoverController: controller,
                  arrowEdge: GlassPopoverArrowEdge.top,
                  onPopoverOpen: () => openCount++,
                  onPopoverClose: () => closeCount++,
                  popoverBuilder: (context, close) => Padding(
                    padding: const EdgeInsets.all(12),
                    child: GlassPalettePicker<Color>(
                      title: 'Choose Color',
                      style: GlassPaletteStyle.palette,
                      value: selected,
                      onChanged: (c) {
                        setState(() => selected = c);
                        close();
                      },
                      options: const [
                        GlassPaletteOption.color(
                          value: CupertinoColors.systemRed,
                          color: CupertinoColors.systemRed,
                          semanticLabel: 'Red',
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
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        final popover = tester.widget<GlassPopover>(find.byType(GlassPopover));
        expect(popover.showArrow, isTrue);
        expect(popover.arrowEdge, GlassPopoverArrowEdge.top);

        await tester.tap(find.byType(GlassColorWell));
        await tester.pumpAndSettle();

        expect(openCount, 1);
        expect(controller.isOpen, isTrue);
        expect(find.text('Choose Color'), findsOneWidget);

        await tester.tap(find.bySemanticsLabel('Green').last);
        await tester.pumpAndSettle();

        expect(selected, CupertinoColors.systemGreen);
        expect(closeCount, 1);
        expect(controller.isOpen, isFalse);
      },
    );
  });

  group('GlassColorWell alpha, semantics, keyboard & quality tiers', () {
    testWidgets(
      'formats hex and alpha semantics and renders across Light/Dark & qualities',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          for (final quality in GlassQuality.values) {
            for (final brightness in Brightness.values) {
              await tester.pumpWidget(
                CupertinoApp(
                  theme: CupertinoThemeData(brightness: brightness),
                  home: Center(
                    child: GlassColorWell(
                      color: const Color(0x80FF2D55),
                      supportsAlpha: true,
                      showAlphaCheckerboard: brightness == Brightness.dark,
                      quality: quality,
                      semanticLabel: 'Stroke color',
                      onPressed: () {},
                    ),
                  ),
                ),
              );
              expect(tester.takeException(), isNull);
            }
          }

          final node =
              tester.getSemantics(find.bySemanticsLabel('Stroke color'));
          expect(node.value, contains('#FF2D55'));
          expect(node.value, contains('50%'));
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets('supports keyboard activation and Reduce Motion',
        (tester) async {
      int activated = 0;
      await tester.pumpWidget(
        CupertinoApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Center(
              child: GlassColorWell(
                color: const Color(0xFFFFFFFF),
                onPressed: () => activated++,
              ),
            ),
          ),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();

      expect(activated, 1);
    });
  });
}

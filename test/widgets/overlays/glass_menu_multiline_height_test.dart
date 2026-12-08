import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

const _pillColor = Color(0xFF123456);

Finder _pillFinder() => find.byWidgetPredicate(
      (w) =>
          w is Container &&
          w.decoration is BoxDecoration &&
          (w.decoration! as BoxDecoration).color == _pillColor,
    );

Finder _scrollViewFinder() => find.byType(SingleChildScrollView);

Widget _buildHost({
  Key? menuKey,
  required List<Widget> items,
  double menuWidth = 220,
  TextScaler textScaler = TextScaler.noScaling,
  TextDirection textDirection = TextDirection.ltr,
  bool boldText = false,
}) {
  return MaterialApp(
    home: Directionality(
      textDirection: textDirection,
      child: MediaQuery(
        data: MediaQueryData(
          size: const Size(500, 900),
          textScaler: textScaler,
          boldText: boldText,
        ),
        child: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: 40),
              child: GlassMenu(
                key: menuKey,
                menuWidth: menuWidth,
                selectionColor: _pillColor,
                trigger: const SizedBox(
                  width: 100,
                  height: 44,
                  child: Center(child: Text('Open')),
                ),
                items: items,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('GlassMenu multiline row height pre-measurement (#513)', () {
    testWidgets(
      'six short maxLines: 2 rows match single-line panel height with zero tail and aligned hover pill',
      (tester) async {
        tester.view.physicalSize = const Size(500, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        Future<double> measurePanelHeight({required int maxLines}) async {
          await tester.pumpWidget(
            _buildHost(
              menuKey: ValueKey('menu-$maxLines'),
              items: [
                for (var i = 0; i < 6; i++)
                  GlassMenuItem(
                    key: ValueKey('row-$i'),
                    title: 'Short $i',
                    maxLines: maxLines,
                    onTap: () {},
                  ),
              ],
            ),
          );
          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();
          final height = tester.getSize(_scrollViewFinder()).height;
          return height;
        }

        final singleLineHeight = await measurePanelHeight(maxLines: 1);
        final multiLineHeight = await measurePanelHeight(maxLines: 2);

        // 6 * 44 + 5 * 2 (gaps) + 24 (top + bottom padding) = 298.0.
        expect(singleLineHeight, closeTo(298.0, 0.5));
        expect(multiLineHeight, closeTo(singleLineHeight, 0.5));

        // Non-scrollable: natural content fits exact panel viewport.
        final scroll =
            tester.widget<SingleChildScrollView>(_scrollViewFinder());
        expect(scroll.physics, isA<NeverScrollableScrollPhysics>());

        // Hover pill aligns strictly with the last row (no cumulative drift).
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);

        final lastRowRect = tester.getRect(find.byKey(const ValueKey('row-5')));
        await mouse.moveTo(lastRowRect.center);
        await tester.pumpAndSettle();

        final pillRect = tester.getRect(_pillFinder());
        expect(pillRect.top, closeTo(lastRowRect.top, 0.5));
        expect(pillRect.height, closeTo(lastRowRect.height, 0.5));
      },
    );

    testWidgets(
      'slide-to-select activates every row accurately for six short maxLines: 2 items',
      (tester) async {
        tester.view.physicalSize = const Size(500, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final tapped = <int>[];
        for (var target = 0; target < 6; target++) {
          tapped.clear();
          await tester.pumpWidget(
            _buildHost(
              items: [
                for (var i = 0; i < 6; i++)
                  GlassMenuItem(
                    key: ValueKey('item-$i'),
                    title: 'Short $i',
                    maxLines: 2,
                    onTap: () => tapped.add(i),
                  ),
              ],
            ),
          );
          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();

          final rowCenter =
              tester.getCenter(find.byKey(ValueKey('item-$target')));
          final touch = await tester.startGesture(rowCenter);
          await tester.pump();
          await touch.up();
          await tester.pumpAndSettle();

          expect(tapped, [target], reason: 'target row $target drifted');
        }
      },
    );

    testWidgets(
      'mixed single-line, wrapping 2-line, 3-line, subtitle, and trailing rows match laid-out heights',
      (tester) async {
        tester.view.physicalSize = const Size(500, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final tapped = <String>[];
        await tester.pumpWidget(
          _buildHost(
            menuWidth: 220,
            items: [
              GlassMenuItem(
                key: const ValueKey('short'),
                title: 'Hi',
                maxLines: 2,
                icon: const Icon(CupertinoIcons.star),
                onTap: () => tapped.add('short'),
              ),
              GlassMenuItem(
                key: const ValueKey('wrap2'),
                title: 'A long title that wraps across two lines easily',
                maxLines: 2,
                icon: const Icon(CupertinoIcons.doc),
                trailing: const Icon(CupertinoIcons.checkmark, size: 18),
                onTap: () => tapped.add('wrap2'),
              ),
              GlassMenuItem(
                key: const ValueKey('newlines2'),
                title: 'Line 1\nLine 2\nLine 3',
                maxLines: 2,
                onTap: () => tapped.add('newlines2'),
              ),
              GlassMenuItem(
                key: const ValueKey('newlines3'),
                title: 'Line 1\nLine 2\nLine 3',
                maxLines: 3,
                onTap: () => tapped.add('newlines3'),
              ),
              GlassMenuItem(
                key: const ValueKey('sub'),
                title: 'With sub',
                subtitle: 'Secondary detail',
                maxLines: 2,
                onTap: () => tapped.add('sub'),
              ),
              GlassMenuItem(
                key: const ValueKey('sizedTrailing'),
                title: 'Wide trailing wrap test',
                maxLines: 2,
                trailing: const SizedBox(width: 48, height: 16),
                onTap: () => tapped.add('sizedTrailing'),
              ),
              const GlassMenuDivider(),
              const GlassMenuLabel(title: 'Section'),
              GlassMenuItem(
                key: const ValueKey('after'),
                title: 'Tail',
                maxLines: 2,
                onTap: () => tapped.add('after'),
              ),
            ],
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        final shortH =
            tester.getSize(find.byKey(const ValueKey('short'))).height;
        final wrap2H =
            tester.getSize(find.byKey(const ValueKey('wrap2'))).height;
        final nl2H =
            tester.getSize(find.byKey(const ValueKey('newlines2'))).height;
        final nl3H =
            tester.getSize(find.byKey(const ValueKey('newlines3'))).height;
        final subH = tester.getSize(find.byKey(const ValueKey('sub'))).height;
        final sizedTrailingH =
            tester.getSize(find.byKey(const ValueKey('sizedTrailing'))).height;
        final afterH =
            tester.getSize(find.byKey(const ValueKey('after'))).height;

        expect(shortH, closeTo(44.0, 0.5));
        expect(wrap2H, greaterThan(44.0));
        expect(nl2H, greaterThan(44.0));
        expect(nl3H, greaterThan(nl2H));

        final expectedTotal = 24.0 + // top + bottom padding
            shortH +
            wrap2H +
            nl2H +
            nl3H +
            subH +
            sizedTrailingH +
            const GlassMenuDivider().height +
            const GlassMenuLabel(title: 'Section').height +
            afterH +
            8 * 2.0; // gaps between 9 entries

        expect(
          tester.getSize(_scrollViewFinder()).height,
          closeTo(expectedTotal, 0.5),
        );

        // Hover pill on the final row right after all mixed-height items.
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);

        final afterRect = tester.getRect(find.byKey(const ValueKey('after')));
        await mouse.moveTo(afterRect.center);
        await tester.pumpAndSettle();
        final pillRect = tester.getRect(_pillFinder());
        expect(pillRect.top, closeTo(afterRect.top, 0.5));
        expect(pillRect.height, closeTo(afterRect.height, 0.5));

        // Slide-to-select release hits the final row cleanly.
        final touch = await tester.startGesture(afterRect.center);
        await tester.pump();
        await touch.up();
        await tester.pumpAndSettle();
        expect(tapped, ['after']);
      },
    );

    testWidgets(
      'submenu card pre-measures short and wrapping maxLines: 2 rows on frame 1',
      (tester) async {
        tester.view.physicalSize = const Size(500, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        var hitLast = false;
        await tester.pumpWidget(
          _buildHost(
            items: [
              GlassMenuItem(
                key: const ValueKey('parent'),
                title: 'More',
                maxLines: 2,
                onTap: () {},
                submenu: [
                  GlassMenuItem(
                    key: const ValueKey('sub-0'),
                    title: 'One',
                    maxLines: 2,
                    onTap: () {},
                  ),
                  GlassMenuItem(
                    key: const ValueKey('sub-1'),
                    title: 'A wrapping submenu row title here',
                    maxLines: 2,
                    onTap: () {},
                  ),
                  GlassMenuItem(
                    key: const ValueKey('sub-2'),
                    title: 'Three',
                    maxLines: 2,
                    onTap: () => hitLast = true,
                  ),
                ],
              ),
              GlassMenuItem(title: 'Other', maxLines: 2, onTap: () {}),
            ],
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('parent')));
        // Pre-measured submenu height is already exact on frame 1 (no jump).
        await tester.pump();
        final frame1H = tester.getSize(_scrollViewFinder().last).height;
        await tester.pumpAndSettle();

        final sub1H =
            tester.getSize(find.byKey(const ValueKey('sub-1'))).height;
        expect(sub1H, greaterThan(44.0));
        final dividerH = const GlassMenuDivider().height;
        final expectedCardH =
            24.0 + 44.0 + dividerH + 44.0 + sub1H + 44.0 + 4 * 2.0;
        final activeScroll = _scrollViewFinder().last;
        expect(frame1H, closeTo(expectedCardH, 0.5));
        expect(
          tester.getSize(activeScroll).height,
          closeTo(expectedCardH, 0.5),
        );

        final lastCenter =
            tester.getCenter(find.byKey(const ValueKey('sub-2')));
        final touch = await tester.startGesture(lastCenter);
        await tester.pump();
        await touch.up();
        await tester.pumpAndSettle();
        expect(hitLast, isTrue);
      },
    );

    testWidgets(
      'invalidates cached row heights when menuWidth shrinks or TextScaler changes',
      (tester) async {
        tester.view.physicalSize = const Size(500, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        // Reuse the EXACT same GlassMenuItem instance list so invalidation is
        // exercised via width and TextScaler checks (not list identity).
        final sharedItems = <Widget>[
          GlassMenuItem(
            key: const ValueKey('flex'),
            title: 'Medium label here',
            maxLines: 2,
            onTap: () {},
          ),
          GlassMenuItem(
            key: const ValueKey('end'),
            title: 'End',
            maxLines: 2,
            onTap: () {},
          ),
        ];

        // Wide enough that 'Medium label here' (17 chars * 17pt Ahem = 289pt)
        // fits on one line (380 - 56 = 324pt).
        await tester.pumpWidget(_buildHost(items: sharedItems, menuWidth: 380));
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        final wideH = tester.getSize(_scrollViewFinder()).height;
        expect(wideH, closeTo(24.0 + 44.0 + 2.0 + 44.0, 0.5));

        // Shrink menuWidth so the exact same instance wraps to 2 lines
        // (220 - 56 = 164pt < 289pt).
        await tester.pumpWidget(_buildHost(items: sharedItems, menuWidth: 220));
        await tester.pumpAndSettle();

        final narrowFlexH =
            tester.getSize(find.byKey(const ValueKey('flex'))).height;
        final narrowH = tester.getSize(_scrollViewFinder()).height;
        expect(narrowFlexH, greaterThan(44.0));
        expect(narrowH, closeTo(24.0 + narrowFlexH + 2.0 + 44.0, 0.5));

        // Bump TextScaler while keeping identical items & width.
        await tester.pumpWidget(
          _buildHost(
            items: sharedItems,
            menuWidth: 220,
            textScaler: const TextScaler.linear(1.8),
          ),
        );
        await tester.pumpAndSettle();

        final scaledFlexH =
            tester.getSize(find.byKey(const ValueKey('flex'))).height;
        final scaledEndH =
            tester.getSize(find.byKey(const ValueKey('end'))).height;
        final scaledPanelH = tester.getSize(_scrollViewFinder()).height;
        expect(
            scaledPanelH, closeTo(24.0 + scaledFlexH + 2.0 + scaledEndH, 0.5));
      },
    );

    testWidgets(
      'supports RTL, custom line height, tall leading icon, and boldText',
      (tester) async {
        tester.view.physicalSize = const Size(500, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _buildHost(
            textDirection: TextDirection.rtl,
            boldText: true,
            items: [
              GlassMenuItem(
                key: const ValueKey('tallStyle'),
                title: 'Tall',
                maxLines: 2,
                titleStyle: const TextStyle(fontSize: 20, height: 2.0),
                onTap: () {},
              ),
              GlassMenuItem(
                key: const ValueKey('tallIcon'),
                title: 'Icon',
                icon: const Icon(CupertinoIcons.heart, size: 40),
                maxLines: 2,
                onTap: () {},
              ),
            ],
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        final tallStyleH =
            tester.getSize(find.byKey(const ValueKey('tallStyle'))).height;
        final tallIconH =
            tester.getSize(find.byKey(const ValueKey('tallIcon'))).height;
        expect(tallStyleH, closeTo(56.0, 0.5)); // 20 * 2.0 + 16
        expect(tallIconH, closeTo(56.0, 0.5)); // 40 + 16
        expect(
          tester.getSize(_scrollViewFinder()).height,
          closeTo(24.0 + tallStyleH + 2.0 + tallIconH, 0.5),
        );
      },
    );

    testWidgets(
      'measures Text trailing shortcuts and height-only SizedBox trailing widgets accurately',
      (tester) async {
        tester.view.physicalSize = const Size(500, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        // menuWidth=320 => row inner width = 320 - 24 - 32 = 264 pt.
        // In Ahem: 'Quick Action' = 12 * 17 = 204 pt (fits 1 line if trailing
        // were assumed 24 pt: 240 pt > 204 pt), while 'Shift+Cmd+K' = 11 * 13
        // = 143 pt leaves only 121 pt, forcing a 2-line wrap.
        await tester.pumpWidget(
          _buildHost(
            menuWidth: 320,
            items: [
              GlassMenuItem(
                key: const ValueKey('shortcut'),
                title: 'Quick Action',
                maxLines: 2,
                trailing: const Text(
                  'Shift+Cmd+K',
                  style: TextStyle(fontSize: 13),
                ),
                onTap: () {},
              ),
              GlassMenuItem(
                key: const ValueKey('tallTrailing'),
                title: 'Box',
                maxLines: 2,
                trailing: const SizedBox(height: 60),
                onTap: () {},
              ),
              GlassMenuItem(
                key: const ValueKey('below'),
                title: 'Below',
                maxLines: 2,
                onTap: () {},
              ),
            ],
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        final shortcutH =
            tester.getSize(find.byKey(const ValueKey('shortcut'))).height;
        final tallTrailingH =
            tester.getSize(find.byKey(const ValueKey('tallTrailing'))).height;
        final belowRect = tester.getRect(find.byKey(const ValueKey('below')));

        expect(shortcutH,
            greaterThan(44.0)); // Wrapped onto 2 lines (2 * lineH + 16)
        expect(tallTrailingH, closeTo(76.0, 0.5)); // 60 + 16
        expect(
          tester.getSize(_scrollViewFinder()).height,
          closeTo(
              24.0 + shortcutH + tallTrailingH + belowRect.height + 4.0, 0.5),
        );

        final scroll =
            tester.widget<SingleChildScrollView>(_scrollViewFinder());
        expect(scroll.physics, isA<NeverScrollableScrollPhysics>());

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        addTearDown(mouse.removePointer);

        await mouse.moveTo(belowRect.center);
        await tester.pumpAndSettle();
        final pillRect = tester.getRect(_pillFinder());
        expect(pillRect.top, closeTo(belowRect.top, 0.5));
        expect(pillRect.height, closeTo(belowRect.height, 0.5));
      },
    );
  });
}

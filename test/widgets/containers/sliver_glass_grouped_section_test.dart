import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

Widget _wrapScrollView(
  List<Widget> slivers, {
  Brightness brightness = Brightness.light,
  ScrollController? controller,
  Axis scrollDirection = Axis.vertical,
  bool reverse = false,
  CupertinoUserInterfaceLevelData? elevation,
}) {
  Widget body = CustomScrollView(
    controller: controller,
    scrollDirection: scrollDirection,
    reverse: reverse,
    slivers: slivers,
  );
  if (elevation != null) {
    body = CupertinoUserInterfaceLevel(data: elevation, child: body);
  }
  return CupertinoApp(
    theme: CupertinoThemeData(brightness: brightness),
    home: CupertinoPageScaffold(
      child: body,
    ),
  );
}

void main() {
  group('SliverGlassGroupedSection lazy building', () {
    testWidgets(
      '.builder lazily builds only visible + cacheExtent rows for 1,000 items',
      (tester) async {
        final builtIndices = <int>{};
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);

        await tester.pumpWidget(
          _wrapScrollView(
            [
              SliverGlassGroupedSection.builder(
                surfaceStyle: GlassSurfaceStyle.solid,
                header: const Text('EMPLOYEES'),
                footer: const Text('1,000 employees'),
                itemCount: 1000,
                itemBuilder: (context, index) {
                  builtIndices.add(index);
                  return GlassListTile(
                    title: Text('Employee $index'),
                  );
                },
              ),
            ],
            controller: scrollController,
          ),
        );

        expect(builtIndices, isNotEmpty);
        expect(
          builtIndices.length,
          lessThan(40),
          reason: 'A 1,000-row lazy sliver must only build viewport + cache.',
        );
        expect(builtIndices.contains(0), isTrue);
        expect(builtIndices.contains(999), isFalse);

        // Scroll far down the list and verify later rows build lazily without
        // materializing the tail of the list or keeping offscreen rows mounted.
        scrollController.jumpTo(20000);
        await tester.pumpAndSettle();
        expect(builtIndices.any((i) => i > 300), isTrue);
        expect(builtIndices.contains(999), isFalse);
        expect(
          find.byType(GlassListTile).evaluate().length,
          lessThan(40),
          reason: 'Only visible rows should remain mounted after scrolling.',
        );
        expect(tester.binding.hasScheduledFrame, isFalse);
      },
    );

    testWidgets(
      '.fixedExtent uses SliverFixedExtentList and lazily builds rows',
      (tester) async {
        final builtIndices = <int>{};
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);

        await tester.pumpWidget(
          _wrapScrollView(
            [
              SliverGlassGroupedSection.fixedExtent(
                surfaceStyle: GlassSurfaceStyle.solid,
                itemExtent: 56,
                itemCount: 1000,
                itemBuilder: (context, index) {
                  builtIndices.add(index);
                  return GlassListTile(
                    title: Text('Fixed $index'),
                  );
                },
              ),
            ],
            controller: scrollController,
          ),
        );

        expect(find.byType(SliverFixedExtentList), findsOneWidget);
        expect(builtIndices.length, lessThan(40));
        expect(builtIndices.contains(0), isTrue);
        expect(builtIndices.contains(999), isFalse);

        // Verify each rendered tile height matches itemExtent.
        final firstTileRect = tester.getRect(find.byType(GlassListTile).first);
        expect(firstTileRect.height, closeTo(56.0, 0.5));

        // Jump directly to the very bottom (O(1) offset calculation skips the
        // middle 900+ rows without ever building them).
        scrollController.jumpTo(scrollController.position.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(builtIndices.contains(999), isTrue);
        expect(builtIndices.contains(500), isFalse);
        expect(builtIndices.length, lessThan(80));
        expect(find.text('Fixed 999'), findsOneWidget);
        expect(tester.binding.hasScheduledFrame, isFalse);
      },
    );
  });

  group('SliverGlassGroupedSection solid surface path', () {
    testWidgets(
      'uses SliverMainAxisGroup + DecoratedSliver + SliverList with zero '
      'AdaptiveGlass widgets and resolves light/dark/elevated/override colors',
      (tester) async {
        ShapeDecoration? decorationOf() {
          final decorated = tester.widget<DecoratedSliver>(
            find.byType(DecoratedSliver),
          );
          return decorated.decoration as ShapeDecoration?;
        }

        // Light mode default (#FFFFFF, 26pt superellipse)
        await tester.pumpWidget(
          _wrapScrollView(
            [
              SliverGlassGroupedSection.builder(
                surfaceStyle: GlassSurfaceStyle.solid,
                itemCount: 3,
                itemBuilder: (context, index) => GlassListTile(
                  title: Text('Row $index'),
                ),
              ),
            ],
          ),
        );
        expect(find.byType(SliverMainAxisGroup), findsOneWidget);
        expect(find.byType(DecoratedSliver), findsOneWidget);
        expect(find.byType(SliverList), findsOneWidget);
        expect(find.byType(AdaptiveGlass), findsNothing);
        expect(decorationOf()!.color, kGlassSolidSurfaceLight);
        expect(
          decorationOf()!.shape,
          const LiquidRoundedSuperellipse(borderRadius: 26),
        );

        // Dark mode default (#1C1C1E)
        await tester.pumpWidget(
          _wrapScrollView(
            [
              SliverGlassGroupedSection.builder(
                surfaceStyle: GlassSurfaceStyle.solid,
                itemCount: 3,
                itemBuilder: (context, index) => GlassListTile(
                  title: Text('Row $index'),
                ),
              ),
            ],
            brightness: Brightness.dark,
          ),
        );
        expect(decorationOf()!.color, kGlassSolidSurfaceDark);

        // Elevated dark mode (#2C2C2E)
        await tester.pumpWidget(
          _wrapScrollView(
            [
              SliverGlassGroupedSection.builder(
                surfaceStyle: GlassSurfaceStyle.solid,
                itemCount: 3,
                itemBuilder: (context, index) => GlassListTile(
                  title: Text('Row $index'),
                ),
              ),
            ],
            brightness: Brightness.dark,
            elevation: CupertinoUserInterfaceLevelData.elevated,
          ),
        );
        expect(decorationOf()!.color, kGlassSolidSurfaceDarkElevated);

        // Explicit CupertinoDynamicColor override
        const customDynamic = CupertinoDynamicColor.withBrightness(
          color: Color(0xFFFAFAFC),
          darkColor: Color(0xFF222226),
        );
        await tester.pumpWidget(
          _wrapScrollView(
            [
              SliverGlassGroupedSection.builder(
                surfaceStyle: GlassSurfaceStyle.solid,
                color: customDynamic,
                shape: const LiquidRoundedRectangle(borderRadius: 18),
                itemCount: 2,
                itemBuilder: (context, index) => GlassListTile(
                  title: Text('Row $index'),
                ),
              ),
            ],
            brightness: Brightness.dark,
          ),
        );
        expect(decorationOf()!.color!.toARGB32(), 0xFF222226);
        expect(
          decorationOf()!.shape,
          const LiquidRoundedRectangle(borderRadius: 18),
        );
      },
    );

    testWidgets(
      'sets avoidsRefraction: false for solid and true for glass',
      (tester) async {
        bool? capturedAvoids;
        GlassSurfaceStyle? capturedStyle;

        Widget probe() => Builder(
              builder: (context) {
                capturedAvoids = context
                    .dependOnInheritedWidgetOfExactType<InheritedLiquidGlass>()
                    ?.avoidsRefraction;
                capturedStyle = InheritedGlassSurfaceStyle.maybeOf(context);
                return const SizedBox(height: 44);
              },
            );

        await tester.pumpWidget(
          _wrapScrollView([
            SliverGlassGroupedSection.builder(
              surfaceStyle: GlassSurfaceStyle.solid,
              itemCount: 1,
              itemBuilder: (_, __) => probe(),
            ),
          ]),
        );
        expect(capturedAvoids, isFalse);
        expect(capturedStyle, GlassSurfaceStyle.solid);

        await tester.pumpWidget(
          _wrapScrollView([
            SliverGlassGroupedSection.builder(
              surfaceStyle: GlassSurfaceStyle.glass,
              quality: GlassQuality.minimal,
              itemCount: 1,
              itemBuilder: (_, __) => probe(),
            ),
          ]),
        );
        expect(capturedAvoids, isTrue);
        expect(capturedStyle, GlassSurfaceStyle.glass);
      },
    );
  });

  group('SliverGlassGroupedSection glass surface memory safety', () {
    testWidgets(
      'bounds AdaptiveGlass backdrop strictly to viewport + edgeBleed on '
      'tall 1,000-row lists while keeping rows lazy across scroll positions',
      (tester) async {
        final builtIndices = <int>{};
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);

        await tester.pumpWidget(
          _wrapScrollView(
            [
              SliverGlassGroupedSection.fixedExtent(
                surfaceStyle: GlassSurfaceStyle.glass,
                quality: GlassQuality.minimal,
                itemExtent: 56,
                itemCount: 1000,
                itemBuilder: (context, index) {
                  builtIndices.add(index);
                  return GlassListTile(title: Text('Glass Row $index'));
                },
              ),
            ],
            controller: scrollController,
          ),
        );

        expect(builtIndices.length, lessThan(40));
        final viewportHeight =
            tester.getSize(find.byType(CustomScrollView)).height;
        final glassBox =
            tester.renderObject<RenderBox>(find.byType(AdaptiveGlass));

        // Total list scrollExtent is 56,000 px, but the AdaptiveGlass backdrop
        // MUST remain bounded near viewportHeight + 2 * edgeBleed (<= +140 pt).
        expect(glassBox.size.height, greaterThan(0));
        expect(
          glassBox.size.height,
          lessThanOrEqualTo(viewportHeight + 140.0),
          reason: 'Glass backdrop must stay viewport-bounded on tall lists.',
        );

        // Scroll to the middle of the 56,000 px list.
        scrollController.jumpTo(28000);
        await tester.pump();
        expect(glassBox.size.height, lessThanOrEqualTo(viewportHeight + 140.0));

        // Scroll to the bottom of the list.
        scrollController.jumpTo(scrollController.position.maxScrollExtent);
        await tester.pump();
        expect(glassBox.size.height, lessThanOrEqualTo(viewportHeight + 140.0));
        expect(find.text('Glass Row 999'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'sizes short glass sections to exact card height and collapses to '
      'Size.zero when scrolled completely off-screen',
      (tester) async {
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);

        await tester.pumpWidget(
          _wrapScrollView(
            [
              SliverGlassGroupedSection.fixedExtent(
                surfaceStyle: GlassSurfaceStyle.glass,
                quality: GlassQuality.minimal,
                margin: EdgeInsets.zero,
                itemExtent: 50,
                itemCount: 3,
                itemBuilder: (_, index) =>
                    GlassListTile(title: Text('Short $index')),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 2000)),
            ],
            controller: scrollController,
          ),
        );

        final glassBox =
            tester.renderObject<RenderBox>(find.byType(AdaptiveGlass));
        expect(glassBox.size.height, closeTo(150.0, 0.5));

        // Scroll the section completely above the viewport.
        scrollController.jumpTo(1200);
        await tester.pump();
        expect(glassBox.size, Size.zero);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group(
      'SliverGlassGroupedSection headers, footers, margins, dividers, corners',
      () {
    testWidgets(
      'applies grouped margin, header/footer typography, default GlassDivider '
      'indents, and custom separatorBuilder',
      (tester) async {
        await tester.pumpWidget(
          _wrapScrollView([
            SliverGlassGroupedSection.builder(
              surfaceStyle: GlassSurfaceStyle.solid,
              header: const Text('NETWORK'),
              footer: const Text('Manage connections'),
              dividerIndent: 56,
              itemCount: 3,
              itemBuilder: (_, index) => GlassListTile(
                leading: const Icon(CupertinoIcons.wifi),
                title: Text('Tile $index'),
              ),
            ),
          ]),
        );

        expect(find.text('NETWORK'), findsOneWidget);
        expect(find.text('Manage connections'), findsOneWidget);

        final padding = tester.widget<SliverPadding>(
          find.byType(SliverPadding),
        );
        expect(
          padding.padding,
          const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        );

        // 3 tiles -> exactly 2 dividers (none after last) with indent 56 & endIndent 16.
        final dividers =
            tester.widgetList<GlassDivider>(find.byType(GlassDivider)).toList();
        expect(dividers, hasLength(2));
        expect(dividers.every((d) => d.indent == 56.0), isTrue);
        expect(dividers.every((d) => d.endIndent == 16.0), isTrue);

        // Custom separatorBuilder overrides default GlassDivider.
        await tester.pumpWidget(
          _wrapScrollView([
            SliverGlassGroupedSection.builder(
              surfaceStyle: GlassSurfaceStyle.solid,
              itemCount: 3,
              itemBuilder: (_, index) => GlassListTile(title: Text('T $index')),
              separatorBuilder: (_, index) => SizedBox(
                key: ValueKey('sep-$index'),
                height: 2,
              ),
            ),
          ]),
        );
        expect(find.byType(GlassDivider), findsNothing);
        expect(find.byKey(const ValueKey('sep-0')), findsOneWidget);
        expect(find.byKey(const ValueKey('sep-1')), findsOneWidget);
        expect(find.byKey(const ValueKey('sep-2')), findsNothing);
      },
    );

    testWidgets(
      'propagates InheritedGlassSectionRow corners for first, middle, last, '
      'and single-item sections',
      (tester) async {
        final captured = <int, BorderRadius?>{};
        Widget probe(int index) => Builder(
              builder: (context) {
                captured[index] = InheritedGlassSectionRow.maybeOf(context);
                return const SizedBox(height: 44);
              },
            );

        await tester.pumpWidget(
          _wrapScrollView([
            SliverGlassGroupedSection.builder(
              surfaceStyle: GlassSurfaceStyle.solid,
              itemCount: 3,
              itemBuilder: (_, index) => probe(index),
            ),
          ]),
        );

        const r26 = Radius.circular(26);
        expect(captured[0], const BorderRadius.vertical(top: r26));
        expect(captured[1], BorderRadius.zero);
        expect(captured[2], const BorderRadius.vertical(bottom: r26));

        // Single-item section carries all four corners and zero dividers.
        captured.clear();
        await tester.pumpWidget(
          _wrapScrollView([
            SliverGlassGroupedSection.fixedExtent(
              surfaceStyle: GlassSurfaceStyle.solid,
              itemExtent: 48,
              itemCount: 1,
              itemBuilder: (_, index) => probe(index),
            ),
          ]),
        );
        expect(captured[0], BorderRadius.circular(26));
        expect(find.byType(GlassDivider), findsNothing);

        // Glass default uses 12pt radius.
        captured.clear();
        await tester.pumpWidget(
          _wrapScrollView([
            SliverGlassGroupedSection.builder(
              surfaceStyle: GlassSurfaceStyle.glass,
              quality: GlassQuality.minimal,
              itemCount: 2,
              itemBuilder: (_, index) => probe(index),
            ),
          ]),
        );
        const r12 = Radius.circular(12);
        expect(captured[0], const BorderRadius.vertical(top: r12));
        expect(captured[1], const BorderRadius.vertical(bottom: r12));
      },
    );

    testWidgets(
      'handles empty (itemCount: 0), unbounded (itemCount: null), and '
      'reverse CustomScrollView cleanly',
      (tester) async {
        // Empty section without header/footer -> zero slivers painted.
        await tester.pumpWidget(
          _wrapScrollView([
            SliverGlassGroupedSection.builder(
              surfaceStyle: GlassSurfaceStyle.solid,
              itemCount: 0,
              itemBuilder: (_, __) => const SizedBox(height: 44),
            ),
          ]),
        );
        expect(find.byType(DecoratedSliver), findsNothing);
        expect(tester.takeException(), isNull);

        // Empty section with header still shows header.
        await tester.pumpWidget(
          _wrapScrollView([
            SliverGlassGroupedSection.builder(
              surfaceStyle: GlassSurfaceStyle.solid,
              header: const Text('EMPTY'),
              itemCount: 0,
              itemBuilder: (_, __) => const SizedBox(height: 44),
            ),
          ]),
        );
        expect(find.text('EMPTY'), findsOneWidget);
        expect(find.byType(DecoratedSliver), findsNothing);

        // Unbounded list (itemCount: null) builds lazily and stops on null.
        await tester.pumpWidget(
          _wrapScrollView([
            SliverGlassGroupedSection.builder(
              surfaceStyle: GlassSurfaceStyle.solid,
              itemBuilder: (_, index) =>
                  index < 4 ? GlassListTile(title: Text('Inf $index')) : null,
            ),
          ]),
        );
        expect(find.text('Inf 0'), findsOneWidget);
        expect(find.text('Inf 3'), findsOneWidget);
        expect(find.text('Inf 4'), findsNothing);

        // Reverse CustomScrollView with glass & clipping paints cleanly.
        await tester.pumpWidget(
          _wrapScrollView(
            [
              SliverGlassGroupedSection.builder(
                surfaceStyle: GlassSurfaceStyle.glass,
                quality: GlassQuality.minimal,
                clipBehavior: Clip.antiAlias,
                itemCount: 20,
                itemBuilder: (_, index) =>
                    GlassListTile(title: Text('Rev $index')),
              ),
            ],
            reverse: true,
          ),
        );
        expect(find.text('Rev 0'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('SliverGlassGroupedSection GlassListTile compatibility', () {
    testWidgets(
      'supports GlassListTile tap, edit selection, swipe actions, and '
      'context menu inside a lazy sliver section',
      (tester) async {
        var tappedIndex = -1;
        var selected0 = false;
        final editController = GlassEditController();
        addTearDown(editController.dispose);

        await tester.pumpWidget(
          CupertinoApp(
            home: CupertinoPageScaffold(
              child: GlassEditScope(
                controller: editController,
                child: StatefulBuilder(
                  builder: (context, setState) => CustomScrollView(
                    slivers: [
                      SliverGlassGroupedSection.builder(
                        surfaceStyle: GlassSurfaceStyle.solid,
                        itemCount: 3,
                        itemBuilder: (context, index) => GlassListTile(
                          key: ValueKey('row-$index'),
                          title: Text('Item $index'),
                          onTap: () => tappedIndex = index,
                          canSelect: true,
                          isSelected: index == 0 && selected0,
                          onSelectedChanged: index == 0
                              ? (v) => setState(() => selected0 = v)
                              : null,
                          trailingSwipeActions: [
                            GlassSwipeAction(
                              icon: const Icon(CupertinoIcons.trash),
                              label: const Text('Delete'),
                              isDestructive: true,
                              onTap: () {},
                            ),
                          ],
                          contextMenuActions: [
                            GlassContextMenuAction(
                              onPressed: () {},
                              child: const Text('Inspect'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        // 1. Tap works
        await tester.tap(find.text('Item 1'));
        await tester.pump();
        expect(tappedIndex, 1);

        // 2. Swipe actions auto-inherit solidVibrancy from InheritedGlassSurfaceStyle
        final swipeWidget = tester.widget<GlassSwipeActions>(
          find.byType(GlassSwipeActions).first,
        );
        expect(swipeWidget.style, GlassSwipeActionStyle.solidVibrancy);

        // 3. Context menu inherits top-only card corners on row 0
        final contextMenu0 = tester.widget<GlassContextMenu>(
          find.byType(GlassContextMenu).first,
        );
        expect(
          contextMenu0.rowCorners,
          const BorderRadius.vertical(top: Radius.circular(26)),
        );

        // 4. Edit-mode selection toggle works
        editController.startEditing();
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(CupertinoIcons.circle).first);
        await tester.pump();
        expect(selected0, isTrue);
        expect(
            find.byIcon(CupertinoIcons.checkmark_circle_fill), findsOneWidget);
      },
    );

    testWidgets(
      '.fixedExtent paints non-interactive separator behind row so bottom '
      'edge taps reach the tile and swipe drawers cover the hairline',
      (tester) async {
        var tileTapped = false;
        var sepTapped = false;

        await tester.pumpWidget(
          _wrapScrollView([
            SliverGlassGroupedSection.fixedExtent(
              surfaceStyle: GlassSurfaceStyle.solid,
              itemExtent: 56,
              itemCount: 2,
              itemBuilder: (_, index) => GlassListTile(
                key: ValueKey('fixed-row-$index'),
                title: Text('Row $index'),
                onTap: () {
                  if (index == 0) tileTapped = true;
                },
              ),
              separatorBuilder: (_, __) => GestureDetector(
                onTap: () => sepTapped = true,
                child: const SizedBox(height: 16),
              ),
            ),
          ]),
        );

        // Separator sits BEFORE row in Stack (paints behind row & swipe
        // drawers) and is wrapped in IgnorePointer.
        final rowStack = tester.widget<Stack>(
          find
              .descendant(
                of: find.byType(SliverFixedExtentList),
                matching: find.byType(Stack),
              )
              .first,
        );
        expect(rowStack.children, hasLength(2));
        expect(rowStack.children.first, isA<Positioned>());
        expect((rowStack.children.first as Positioned).child,
            isA<IgnorePointer>());
        expect(rowStack.children.last, isA<InheritedGlassSectionRow>());

        // Tapping right on the bottom 4 px edge (over the 16 px custom
        // separator) still hits the GlassListTile and never the separator.
        final tileRect = tester.getRect(find.byType(GlassListTile).first);
        await tester.tapAt(Offset(tileRect.center.dx, tileRect.bottom - 4.0));
        await tester.pump();
        expect(tileTapped, isTrue);
        expect(sepTapped, isFalse);
      },
    );
  });

  group('SliverGlassGroupedSection scroll stability, isolation & reverse', () {
    testWidgets(
      'keeps tall glass backdrop height strictly constant across scroll '
      'positions so Impeller geometry mattes never rebuild mid-scroll',
      (tester) async {
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);

        await tester.pumpWidget(
          _wrapScrollView(
            [
              const SliverToBoxAdapter(child: SizedBox(height: 200)),
              SliverGlassGroupedSection.fixedExtent(
                surfaceStyle: GlassSurfaceStyle.glass,
                quality: GlassQuality.minimal,
                margin: EdgeInsets.zero,
                itemExtent: 56,
                itemCount: 100,
                itemBuilder: (_, index) =>
                    GlassListTile(title: Text('Stable $index')),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 200)),
            ],
            controller: scrollController,
          ),
        );

        final viewportHeight =
            tester.getSize(find.byType(CustomScrollView)).height;
        // Default glass radius is 12 -> edgePad = max(24, 64) = 64.
        final expectedConstantHeight = viewportHeight + 2.0 * 64.0;
        final glassBox =
            tester.renderObject<RenderBox>(find.byType(AdaptiveGlass));

        final maxScroll = scrollController.position.maxScrollExtent;
        final probeOffsets = <double>[
          0.0,
          100.0,
          200.0,
          230.0,
          264.0,
          1500.0,
          maxScroll - 300.0,
          maxScroll - 100.0,
          maxScroll,
        ];

        for (final offset in probeOffsets) {
          scrollController.jumpTo(offset);
          await tester.pump();
          expect(
            glassBox.size.height,
            closeTo(expectedConstantHeight, 0.5),
            reason:
                'Backdrop height changed at scroll=$offset (would thrash SDF '
                'geometry matte texture on Impeller).',
          );
        }
      },
    );

    testWidgets(
      'keeps short glass sections grouped in ancestor LiquidGlassLayer, '
      'auto-promotes tall sections to useOwnLayer with zero frame-0 bleed, '
      'and isolates unbounded sections immediately',
      (tester) async {
        // 1. Short section inside LiquidGlassLayer stays grouped (useOwnLayer: false).
        await tester.pumpWidget(
          CupertinoApp(
            home: CupertinoPageScaffold(
              child: LiquidGlassLayer(
                child: CustomScrollView(
                  slivers: [
                    SliverGlassGroupedSection.fixedExtent(
                      surfaceStyle: GlassSurfaceStyle.glass,
                      quality: GlassQuality.minimal,
                      margin: EdgeInsets.zero,
                      itemExtent: 50,
                      itemCount: 3,
                      itemBuilder: (_, i) =>
                          GlassListTile(title: Text('Short $i')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();
        final shortGlass =
            tester.widget<AdaptiveGlass>(find.byType(AdaptiveGlass));
        expect(shortGlass.useOwnLayer, isFalse);
        expect(tester.binding.hasScheduledFrame, isFalse);

        // 2. Tall section inside LiquidGlassLayer with useOwnLayer: false clamps
        //    tightly to visibleRect on frame 0 (zero overhang bleed), then
        //    promotes to useOwnLayer: true on frame 1 with ClipRectLayer.
        await tester.pumpWidget(
          CupertinoApp(
            key: const ValueKey('tall-in-layer'),
            home: CupertinoPageScaffold(
              child: LiquidGlassLayer(
                child: CustomScrollView(
                  slivers: [
                    const SliverToBoxAdapter(child: SizedBox(height: 150)),
                    SliverGlassGroupedSection.fixedExtent(
                      surfaceStyle: GlassSurfaceStyle.glass,
                      quality: GlassQuality.minimal,
                      margin: EdgeInsets.zero,
                      itemExtent: 56,
                      itemCount: 100,
                      itemBuilder: (_, i) =>
                          GlassListTile(title: Text('Tall $i')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        final viewportHeight =
            tester.getSize(find.byType(CustomScrollView)).height;
        final frame0Box =
            tester.renderObject<RenderBox>(find.byType(AdaptiveGlass));
        // Frame 0: visible height is viewportHeight - 150 (no overhang past sliver).
        expect(frame0Box.size.height, closeTo(viewportHeight - 150.0, 0.5));

        // Frame 1: promoted to own layer with constant buffered backdrop + clip.
        await tester.pump();
        final promotedGlass =
            tester.widget<AdaptiveGlass>(find.byType(AdaptiveGlass));
        expect(promotedGlass.useOwnLayer, isTrue);
        expect(
          frame0Box.size.height,
          closeTo(viewportHeight + 128.0, 0.5),
        );
        expect(
          tester.layers.whereType<ClipRectLayer>(),
          isNotEmpty,
        );
        expect(tester.binding.hasScheduledFrame, isFalse);

        // 3. Unbounded section (itemCount: null) starts in own layer on frame 0.
        await tester.pumpWidget(
          CupertinoApp(
            key: const ValueKey('unbounded-in-layer'),
            home: CupertinoPageScaffold(
              child: LiquidGlassLayer(
                child: CustomScrollView(
                  slivers: [
                    SliverGlassGroupedSection.builder(
                      surfaceStyle: GlassSurfaceStyle.glass,
                      quality: GlassQuality.minimal,
                      itemBuilder: (_, i) =>
                          GlassListTile(title: Text('Unbounded $i')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        final unboundedGlass =
            tester.widget<AdaptiveGlass>(find.byType(AdaptiveGlass));
        expect(unboundedGlass.useOwnLayer, isTrue);
      },
    );

    testWidgets(
      'aligns glass backdrop, clipping, and row corners accurately when '
      'scrolled in reverse: true (AxisDirection.up) and horizontal reverse '
      '(AxisDirection.left)',
      (tester) async {
        final captured = <int, BorderRadius?>{};
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);

        await tester.pumpWidget(
          _wrapScrollView(
            [
              SliverGlassGroupedSection.fixedExtent(
                surfaceStyle: GlassSurfaceStyle.glass,
                quality: GlassQuality.minimal,
                clipBehavior: Clip.antiAlias,
                margin: EdgeInsets.zero,
                itemExtent: 50,
                itemCount: 40,
                itemBuilder: (_, index) => Builder(
                  builder: (context) {
                    captured[index] = InheritedGlassSectionRow.maybeOf(context);
                    return GlassListTile(title: Text('Rev $index'));
                  },
                ),
              ),
            ],
            controller: scrollController,
            reverse: true,
          ),
        );

        final viewportRect = tester.getRect(find.byType(CustomScrollView));
        final glassBox =
            tester.renderObject<RenderBox>(find.byType(AdaptiveGlass));

        // Item 0 sits at the bottom of a reversed vertical list -> bottom corners.
        expect(
          captured[0],
          const BorderRadius.vertical(bottom: Radius.circular(12)),
        );
        // Backdrop covers the entire visible viewport and aligns its bottom
        // edge with the viewport bottom (item 0's true trailing edge).
        final bgRectAtStart =
            glassBox.localToGlobal(Offset.zero) & glassBox.size;
        expect(bgRectAtStart.bottom, closeTo(viewportRect.bottom, 0.5));
        expect(bgRectAtStart.top, lessThanOrEqualTo(viewportRect.top));

        // Mid-list scroll: backdrop covers full viewport with overhang on both sides.
        scrollController.jumpTo(500);
        await tester.pump();
        final bgRectMid = glassBox.localToGlobal(Offset.zero) & glassBox.size;
        expect(bgRectMid.top, lessThan(viewportRect.top));
        expect(bgRectMid.bottom, greaterThan(viewportRect.bottom));
        expect(
          glassBox.size.height,
          closeTo(viewportRect.height + 128.0, 0.5),
        );

        // Scroll all the way to the top (item 39): item 39 gets top corners and
        // backdrop top aligns cleanly with viewport top.
        scrollController.jumpTo(scrollController.position.maxScrollExtent);
        await tester.pump();
        expect(
          captured[39],
          const BorderRadius.vertical(top: Radius.circular(12)),
        );
        final bgRectEnd = glassBox.localToGlobal(Offset.zero) & glassBox.size;
        expect(bgRectEnd.top, closeTo(viewportRect.top, 0.5));
        expect(bgRectEnd.bottom, greaterThanOrEqualTo(viewportRect.bottom));

        // Horizontal reverse (AxisDirection.left): vertical GlassDivider &
        // horizontal right/left row corners.
        final horizCaptured = <int, BorderRadius?>{};
        final horizController = ScrollController();
        addTearDown(horizController.dispose);

        await tester.pumpWidget(
          CupertinoApp(
            key: const ValueKey('horiz-reverse-app'),
            home: CupertinoPageScaffold(
              child: CustomScrollView(
                controller: horizController,
                scrollDirection: Axis.horizontal,
                reverse: true,
                slivers: [
                  SliverGlassGroupedSection.fixedExtent(
                    surfaceStyle: GlassSurfaceStyle.glass,
                    quality: GlassQuality.minimal,
                    clipBehavior: Clip.antiAlias,
                    margin: EdgeInsets.zero,
                    itemExtent: 120,
                    itemCount: 20,
                    itemBuilder: (_, index) => Builder(
                      builder: (context) {
                        horizCaptured[index] =
                            InheritedGlassSectionRow.maybeOf(context);
                        return Center(child: Text('H $index'));
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        expect(
          horizCaptured[0],
          const BorderRadius.horizontal(right: Radius.circular(12)),
        );
        final firstDivider =
            tester.widget<GlassDivider>(find.byType(GlassDivider).first);
        expect(firstDivider.axis, Axis.vertical);

        horizController.jumpTo(horizController.position.maxScrollExtent);
        await tester.pump();
        expect(
          horizCaptured[19],
          const BorderRadius.horizontal(left: Radius.circular(12)),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'scrolls GlassQuality.premium tall glass section inside LiquidGlassLayer '
      'cleanly under both Skia and Impeller with constant backdrop height',
      (tester) async {
        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);

        await tester.pumpWidget(
          CupertinoApp(
            home: CupertinoPageScaffold(
              child: LiquidGlassLayer(
                child: CustomScrollView(
                  controller: scrollController,
                  slivers: [
                    const SliverToBoxAdapter(child: SizedBox(height: 120)),
                    SliverGlassGroupedSection.fixedExtent(
                      surfaceStyle: GlassSurfaceStyle.glass,
                      quality: GlassQuality.premium,
                      margin: EdgeInsets.zero,
                      itemExtent: 56,
                      itemCount: 80,
                      itemBuilder: (_, index) =>
                          GlassListTile(title: Text('Premium $index')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        // Settle promotion to own layer & shader pre-warm.
        await tester.pumpAndSettle();

        final viewportHeight =
            tester.getSize(find.byType(CustomScrollView)).height;
        final expectedHeight = viewportHeight + 128.0;
        final glassBox =
            tester.renderObject<RenderBox>(find.byType(AdaptiveGlass));
        final glassWidget =
            tester.widget<AdaptiveGlass>(find.byType(AdaptiveGlass));
        expect(glassWidget.useOwnLayer, isTrue);
        expect(glassBox.size.height, closeTo(expectedHeight, 0.5));

        for (final pos in [100.0, 200.0, 1200.0, 3000.0]) {
          scrollController.jumpTo(pos);
          await tester.pump();
          expect(glassBox.size.height, closeTo(expectedHeight, 0.5));
        }
        expect(tester.takeException(), isNull);
      },
    );
  });
}

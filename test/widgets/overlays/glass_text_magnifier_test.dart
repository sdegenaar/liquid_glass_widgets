import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() {
  Widget wrapApp(
    Widget child, {
    Brightness brightness = Brightness.light,
    GlassThemeData? theme,
    bool reduceMotion = false,
  }) {
    return GlassTheme(
      data: theme ?? const GlassThemeData.ios27(),
      child: GlassAccessibilityScope(
        reduceMotion: reduceMotion,
        child: CupertinoApp(
          theme: CupertinoThemeData(brightness: brightness),
          home: CupertinoPageScaffold(
            child: child,
          ),
        ),
      ),
    );
  }

  MagnifierInfo infoAt({
    required Offset gesture,
    Offset? caretCenter,
  }) {
    final c = caretCenter ?? gesture;
    return MagnifierInfo(
      globalGesturePosition: gesture,
      caretRect: Rect.fromCenter(center: c, width: 2.0, height: 20.0),
      fieldBounds: const Rect.fromLTWH(20, 260, 360, 56),
      currentLineBoundaries: Rect.fromCenter(center: c, width: 320, height: 22),
    );
  }

  group('GlassTextMagnifier', () {
    testWidgets(
      'renders 115x85pt 1.25x RawMagnifier with sibling AdaptiveGlass lens 75pt above caret',
      (tester) async {
        tester.view.physicalSize = const Size(402, 874);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final controller = MagnifierController();
        addTearDown(controller.removeFromOverlay);
        final info = ValueNotifier<MagnifierInfo>(
          infoAt(gesture: const Offset(201, 400)),
        );
        addTearDown(info.dispose);

        await tester.pumpWidget(
          wrapApp(
            Stack(
              children: [
                GlassTextMagnifier(
                  controller: controller,
                  magnifierInfo: info,
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        final rawFinder = find.byType(RawMagnifier);
        expect(rawFinder, findsOneWidget);
        final raw = tester.widget<RawMagnifier>(rawFinder);
        expect(raw.size, GlassTextMagnifier.kDefaultSize);
        expect(
          raw.magnificationScale,
          GlassTextMagnifier.kDefaultMagnificationScale,
        );
        expect(
          raw.focalPointOffset.dy,
          closeTo(GlassTextMagnifier.kDefaultAboveCaretOffset, 0.5),
        );

        final rect = tester.getRect(rawFinder);
        expect(rect.width, closeTo(115.0, 0.5));
        expect(rect.height, closeTo(85.0, 0.5));
        expect(rect.center.dx, closeTo(201.0, 0.5));
        expect(rect.center.dy, closeTo(400.0 - 75.0, 0.5));

        // AdaptiveGlass sits as a sibling overlay above RawMagnifier (never
        // wrapped in an ancestor Opacity) and uses non-pinching edge-only
        // refraction (no paraxial fold/pinch across interior characters).
        final glassFinder = find.byType(AdaptiveGlass);
        expect(glassFinder, findsOneWidget);
        expect(
          find.ancestor(of: glassFinder, matching: find.byType(Opacity)),
          findsNothing,
        );
        final glassSettings =
            tester.widget<AdaptiveGlass>(glassFinder).settings;
        expect(glassSettings.blur, 0.0);
        expect(glassSettings.frost, 0.0);
        expect(glassSettings.refractiveIndex, lessThanOrEqualTo(1.10));
        expect(glassSettings.lensWarp, isNotNull);
        expect(glassSettings.lensWarp!.displacement, closeTo(-15.5, 0.01));
        expect(glassSettings.lensWarp!.bevel, closeTo(11.5, 0.01));
      },
    );

    testWidgets(
      'clamps horizontally inside edge padding and compensates focalPointOffset.dx',
      (tester) async {
        tester.view.physicalSize = const Size(402, 874);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final controller = MagnifierController();
        // Near left screen edge (x = 20): raw left = 20 - 57.5 = -37.5,
        // clamped to 10.0 → horizontal compensation = -47.5.
        final info = ValueNotifier<MagnifierInfo>(
          infoAt(gesture: const Offset(20, 400)),
        );
        addTearDown(info.dispose);

        await tester.pumpWidget(
          wrapApp(
            Stack(
              children: [
                GlassTextMagnifier(
                  controller: controller,
                  magnifierInfo: info,
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        final rect = tester.getRect(find.byType(RawMagnifier));
        expect(
          rect.left,
          closeTo(GlassTextMagnifier.kDefaultHorizontalEdgePadding, 0.5),
        );

        final raw = tester.widget<RawMagnifier>(find.byType(RawMagnifier));
        expect(raw.focalPointOffset.dx, lessThan(-40.0));
      },
    );

    testWidgets(
      'hides when finger drags past hideBelowThreshold below the caret line',
      (tester) async {
        final controller = MagnifierController();
        addTearDown(controller.removeFromOverlay);
        final info = ValueNotifier<MagnifierInfo>(
          infoAt(gesture: const Offset(200, 400)),
        );
        addTearDown(info.dispose);

        await tester.pumpWidget(
          wrapApp(
            Builder(
              builder: (context) => CupertinoButton(
                onPressed: () {
                  controller.show(
                    context: context,
                    builder: (_) => GlassTextMagnifier(
                      controller: controller,
                      magnifierInfo: info,
                    ),
                  );
                },
                child: const Text('Show'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Show'));
        await tester.pumpAndSettle();
        expect(find.byType(RawMagnifier), findsOneWidget);

        // Drag 80 pt below the caret line (> 48 pt threshold) → hides cleanly.
        info.value = infoAt(
          gesture: const Offset(200, 480),
          caretCenter: const Offset(200, 400),
        );
        await tester.pumpAndSettle();
        expect(find.byType(RawMagnifier), findsNothing);
      },
    );

    testWidgets('respects reduceMotion and renders across styles and qualities',
        (tester) async {
      for (final style in [
        const GlassThemeData.ios27(),
        const GlassThemeData.ios26(),
        const GlassThemeData.classic(),
      ]) {
        for (final quality in GlassQuality.values) {
          final controller = MagnifierController();
          final info = ValueNotifier<MagnifierInfo>(
            infoAt(gesture: const Offset(200, 400)),
          );
          await tester.pumpWidget(
            wrapApp(
              Stack(
                children: [
                  GlassTextMagnifier(
                    controller: controller,
                    magnifierInfo: info,
                    quality: quality,
                  ),
                ],
              ),
              theme: style,
              brightness: Brightness.dark,
              reduceMotion: true,
            ),
          );
          await tester.pump();
          expect(find.byType(RawMagnifier), findsOneWidget);
          info.dispose();
        }
      }
    });

    testWidgets(
      'adaptiveConfiguration builds on iOS/Android and returns null on desktop',
      (tester) async {
        final controller = MagnifierController();
        addTearDown(controller.removeFromOverlay);
        final info = ValueNotifier<MagnifierInfo>(
          infoAt(gesture: const Offset(200, 400)),
        );
        addTearDown(info.dispose);

        late BuildContext captured;
        await tester.pumpWidget(
          wrapApp(
            Builder(
              builder: (context) {
                captured = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        for (final mobilePlatform in [
          TargetPlatform.iOS,
          TargetPlatform.android,
        ]) {
          debugDefaultTargetPlatformOverride = mobilePlatform;
          expect(
            GlassTextMagnifier.adaptiveConfiguration
                .magnifierBuilder(captured, controller, info),
            isA<GlassTextMagnifier>(),
          );
          expect(
            GlassTextMagnifier.configuration()
                .magnifierBuilder(captured, controller, info),
            isA<GlassTextMagnifier>(),
          );
        }

        for (final nonMobilePlatform in [
          TargetPlatform.macOS,
          TargetPlatform.windows,
          TargetPlatform.linux,
          TargetPlatform.fuchsia,
        ]) {
          debugDefaultTargetPlatformOverride = nonMobilePlatform;
          expect(
            GlassTextMagnifier.adaptiveConfiguration
                .magnifierBuilder(captured, controller, info),
            isNull,
          );
          expect(
            GlassTextMagnifier.configuration()
                .magnifierBuilder(captured, controller, info),
            isNull,
          );
          // Explicit mobileOnly: false enables magnifier on non-mobile targets.
          expect(
            GlassTextMagnifier.configuration(mobileOnly: false)
                .magnifierBuilder(captured, controller, info),
            isA<GlassTextMagnifier>(),
          );
        }

        debugDefaultTargetPlatformOverride = null;
      },
    );

    testWidgets(
      'glass text inputs default to GlassTextMagnifier.adaptiveConfiguration and honour overrides',
      (tester) async {
        await tester.pumpWidget(
          wrapApp(
            Column(
              children: [
                const GlassTextField(key: Key('default')),
                GlassTextField(
                  key: const Key('disabled'),
                  magnifierConfiguration: TextMagnifierConfiguration.disabled,
                ),
                const GlassTextField.search(key: Key('search')),
                const GlassTextArea(key: Key('area')),
                const GlassPasswordField(key: Key('password')),
                const GlassSearchBar(key: Key('searchbar')),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        CupertinoTextField fieldFor(Key key) =>
            tester.widget<CupertinoTextField>(
              find.descendant(
                of: find.byKey(key),
                matching: find.byType(CupertinoTextField),
              ),
            );

        expect(
          fieldFor(const Key('default')).magnifierConfiguration,
          GlassTextMagnifier.adaptiveConfiguration,
        );
        expect(
          fieldFor(const Key('disabled')).magnifierConfiguration,
          TextMagnifierConfiguration.disabled,
        );
        expect(
          fieldFor(const Key('search')).magnifierConfiguration,
          GlassTextMagnifier.adaptiveConfiguration,
        );
        expect(
          fieldFor(const Key('area')).magnifierConfiguration,
          GlassTextMagnifier.adaptiveConfiguration,
        );
        expect(
          fieldFor(const Key('password')).magnifierConfiguration,
          GlassTextMagnifier.adaptiveConfiguration,
        );
        expect(
          fieldFor(const Key('searchbar')).magnifierConfiguration,
          GlassTextMagnifier.adaptiveConfiguration,
        );

        void noopToggle(bool _) {}
        final cfg = GlassSearchBarConfig(onSearchToggle: noopToggle);
        expect(
          cfg.magnifierConfiguration,
          GlassTextMagnifier.adaptiveConfiguration,
        );
      },
    );

    testWidgets(
      'updates CurvedAnimation curve when animationCurve changes in didUpdateWidget',
      (tester) async {
        final controller = MagnifierController();
        addTearDown(controller.removeFromOverlay);
        final info = ValueNotifier<MagnifierInfo>(
          infoAt(gesture: const Offset(201, 400)),
        );
        addTearDown(info.dispose);

        await tester.pumpWidget(
          wrapApp(
            Stack(
              children: [
                GlassTextMagnifier(
                  controller: controller,
                  magnifierInfo: info,
                  animationCurve: Curves.linear,
                ),
              ],
            ),
          ),
        );
        controller.animationController!
          ..stop()
          ..value = 0.5;
        await tester.pump();

        expect(
          tester
              .widget<RawMagnifier>(find.byType(RawMagnifier))
              .decoration
              .opacity,
          closeTo(0.5, 1e-6),
        );

        await tester.pumpWidget(
          wrapApp(
            Stack(
              children: [
                GlassTextMagnifier(
                  controller: controller,
                  magnifierInfo: info,
                  animationCurve: const Threshold(0.25),
                ),
              ],
            ),
          ),
        );
        await tester.pump();

        expect(
          tester
              .widget<RawMagnifier>(find.byType(RawMagnifier))
              .decoration
              .opacity,
          closeTo(1.0, 1e-6),
        );
      },
    );
  });
}

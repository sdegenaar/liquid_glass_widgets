import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/engine/glass_face_optics.dart';
import 'package:liquid_glass_widgets/src/renderer/glass_backdrop_group_boundary.dart';
import 'package:liquid_glass_widgets/src/renderer/glass_materialize_scope.dart';

void main() {
  group('Phase 1 — Parity fixes & clear glass presets', () {
    testWidgets('LiquidGlassSettings.clear resolves ios26Clear vs ios27Clear',
        (tester) async {
      late LiquidGlassSettings resolved26;
      late LiquidGlassSettings resolved27;

      await tester.pumpWidget(
        GlassTheme(
          data: GlassThemeData.ios26(),
          child: CupertinoApp(
            home: Builder(
              builder: (context) {
                resolved26 = LiquidGlassSettings.clear(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      expect(resolved26, equals(LiquidGlassSettings.ios26Clear));
      expect(resolved26.blur, closeTo(1.8, 0.01));
      expect(resolved26.frost, equals(0.0));
      expect(resolved26.bodyMode, equals(GlassBodyMode.clear));
      expect(resolved26.sizeAdaptive, isFalse);

      await tester.pumpWidget(
        GlassTheme(
          data: GlassThemeData.ios27(),
          child: CupertinoApp(
            home: Builder(
              builder: (context) {
                resolved27 = LiquidGlassSettings.clear(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      expect(resolved27, equals(LiquidGlassSettings.ios27Clear));
      expect(resolved27.blur, closeTo(0.75, 0.01));
      expect(resolved27.saturation, closeTo(1.06, 0.01));
      expect(resolved27.frost, equals(0.0));
      expect(resolved27.bodyMode, equals(GlassBodyMode.clear));
      expect(resolved27.rimShade, closeTo(0.96, 0.01));
      expect(resolved27.rimShadeEnds, equals(0.0));
      expect(resolved27.rimLight, closeTo(1.0, 0.01));

      // iOS 27.0 clearGlass() is appearance-invariant across Light and Dark.
      late LiquidGlassSettings resolved27Dark;
      await tester.pumpWidget(
        GlassTheme(
          data: GlassThemeData(
            brightness: Brightness.dark,
            style: GlassStyle.ios27,
          ),
          child: CupertinoApp(
            home: Builder(
              builder: (context) {
                resolved27Dark = LiquidGlassSettings.clear(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      expect(resolved27Dark, equals(LiquidGlassSettings.ios27Clear));
    });

    testWidgets(
        'GlassSlider dims at 0.5 opacity when disabled (onChanged null)',
        (tester) async {
      await tester.pumpWidget(
        const CupertinoApp(
          home: Center(
            child: SizedBox(
              width: 240,
              child: GlassSlider(
                value: 0.5,
                onChanged: null,
              ),
            ),
          ),
        ),
      );

      final opacities = tester.widgetList<Opacity>(
        find.descendant(
          of: find.byType(GlassSlider),
          matching: find.byType(Opacity),
        ),
      );
      expect(opacities.any((o) => o.opacity == 0.5), isTrue);
    });

    testWidgets(
        'GlassSegmentedControl(enabled: false) blocks taps and dims in fixed & scrollable modes',
        (tester) async {
      var selected = 0;

      // Fixed mode
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: SizedBox(
              width: 260,
              child: GlassSegmentedControl(
                segments: const [
                  GlassSegment(label: 'One'),
                  GlassSegment(label: 'Two'),
                ],
                selectedIndex: selected,
                enabled: false,
                onSegmentSelected: (i) => selected = i,
              ),
            ),
          ),
        ),
      );

      final fixedOpacities = tester.widgetList<GlassControlledOpacity>(
        find.descendant(
          of: find.byType(GlassSegmentedControl),
          matching: find.byType(GlassControlledOpacity),
        ),
      );
      expect(fixedOpacities.any((o) => o.opacity == 0.5), isTrue);
      // Track and indicator must not be wrapped in an outer Opacity saveLayer.
      expect(
        find.ancestor(
          of: find.byType(AdaptiveGlass),
          matching: find.descendant(
            of: find.byType(GlassSegmentedControl),
            matching: find.byType(Opacity),
          ),
        ),
        findsNothing,
      );

      // Under Impeller, the native lens mounts a second warped label copy
      // inside LensContentWarp; target the first matching label and silence
      // missed-hit warnings because enabled: false ignores pointer events.
      await tester.tap(find.text('Two').first, warnIfMissed: false);
      await tester.pump();
      expect(selected, equals(0));

      // Scrollable mode
      await tester.pumpWidget(
        CupertinoApp(
          home: Center(
            child: SizedBox(
              width: 260,
              child: GlassSegmentedControl.scrollable(
                segments: const [
                  GlassSegment(label: 'Alpha'),
                  GlassSegment(label: 'Beta'),
                  GlassSegment(label: 'Gamma'),
                ],
                selectedIndex: selected,
                enabled: false,
                onSegmentSelected: (i) => selected = i,
              ),
            ),
          ),
        ),
      );

      final scrollOpacities = tester.widgetList<GlassControlledOpacity>(
        find.descendant(
          of: find.byType(GlassSegmentedControl),
          matching: find.byType(GlassControlledOpacity),
        ),
      );
      expect(scrollOpacities.any((o) => o.opacity == 0.5), isTrue);
      expect(
        find.ancestor(
          of: find.byType(AdaptiveGlass),
          matching: find.descendant(
            of: find.byType(GlassSegmentedControl),
            matching: find.byType(Opacity),
          ),
        ),
        findsNothing,
      );

      await tester.tap(find.text('Beta').first, warnIfMissed: false);
      await tester.pump();
      expect(selected, equals(0));
    });

    testWidgets(
        'GlassIconButton prominent defaults to primaryColor contrast when enabled and neutral label when disabled',
        (tester) async {
      await tester.pumpWidget(
        CupertinoApp(
          theme: const CupertinoThemeData(
            brightness: Brightness.light,
            primaryColor: CupertinoColors.systemBlue,
          ),
          home: Center(
            child: GlassIconButton(
              icon: const Icon(CupertinoIcons.plus),
              style: GlassButtonStyle.prominent,
              onPressed: () {},
            ),
          ),
        ),
      );

      final enabledIcon = tester.widget<IconTheme>(
        find
            .descendant(
              of: find.byType(GlassIconButton),
              matching: find.byType(IconTheme),
            )
            .last,
      );
      expect(enabledIcon.data.color, equals(CupertinoColors.white));

      await tester.pumpWidget(
        const CupertinoApp(
          theme: CupertinoThemeData(
            brightness: Brightness.light,
            primaryColor: CupertinoColors.systemBlue,
          ),
          home: Center(
            child: GlassIconButton(
              icon: Icon(CupertinoIcons.plus),
              style: GlassButtonStyle.prominent,
              onPressed: null,
            ),
          ),
        ),
      );

      final disabledIcon = tester.widget<IconTheme>(
        find
            .descendant(
              of: find.byType(GlassIconButton),
              matching: find.byType(IconTheme),
            )
            .last,
      );
      expect(disabledIcon.data.color, isNot(equals(CupertinoColors.white)));
    });
  });

  group('Phase 2 — CoreAnimation glassFace & size-adaptive optics', () {
    test('iOS 27 dark matches live CoreAnimation maxLuma ramp (64..104 pt)',
        () {
      final small44 = resolveGlassFaceOptics(LiquidGlassSettings.ios27Dark, 44);
      final edge66 = resolveGlassFaceOptics(LiquidGlassSettings.ios27Dark, 66);
      final med100 = resolveGlassFaceOptics(LiquidGlassSettings.ios27Dark, 100);
      final large160 =
          resolveGlassFaceOptics(LiquidGlassSettings.ios27Dark, 160);

      expect(small44.isActive, isTrue);
      expect(small44.faceBlack, closeTo(0.125, 1e-4));
      expect(small44.faceWhite, closeTo(1.125, 1e-4));
      expect(small44.faceChroma, closeTo(1.30, 1e-4));
      expect(small44.faceMaxLuma, closeTo(0.60, 1e-4));
      expect(small44.bleedStrength, equals(0.0));

      expect(edge66.faceMaxLuma, closeTo(0.5875, 1e-4));
      expect(med100.faceMaxLuma, closeTo(0.375, 1e-4));
      expect(large160.faceMaxLuma, closeTo(0.35, 1e-4));
      expect(large160.bleedStrength, closeTo(0.80, 1e-4));
      expect(large160.bleedSign, equals(-1.0));
    });

    test(
        'extended-range quadratic selector (faceWhite > 1.0001) is exclusive '
        'to ios27Dark and dissolves continuously to identity at presence 0',
        () {
      const heights = <double>[28, 34, 44, 64, 72, 80, 104, 120, 160, 200];
      for (final h in heights) {
        final dark27 = resolveGlassFaceOptics(LiquidGlassSettings.ios27Dark, h);
        final light27 =
            resolveGlassFaceOptics(LiquidGlassSettings.ios27Light, h);
        final dark26 = resolveGlassFaceOptics(LiquidGlassSettings.ios26Dark, h);
        final light26 =
            resolveGlassFaceOptics(LiquidGlassSettings.ios26Light, h);
        expect(dark27.faceWhite, greaterThan(1.0001));
        expect(light27.faceWhite, lessThanOrEqualTo(1.0));
        expect(dark26.faceWhite, lessThanOrEqualTo(1.0));
        expect(light26.faceWhite, lessThanOrEqualTo(1.0));
      }
      final nearZero = resolveGlassFaceOptics(
        LiquidGlassSettings.ios27Dark.copyWith(visibility: 0.002),
        120,
      );
      expect(nearZero.faceWhite, greaterThan(1.0001));
      expect(nearZero.faceWhite, closeTo(1.0, 1e-3));
      expect(nearZero.faceMaxLuma, closeTo(1.0, 2e-3));
      expect(nearZero.faceBlack, closeTo(0.0, 1e-3));
      final inactive = resolveGlassFaceOptics(
        LiquidGlassSettings.ios27Dark.copyWith(visibility: 0.001),
        120,
      );
      expect(inactive.isActive, isFalse);
    });

    test('iOS 27 light matches live CoreAnimation glassBackground constants',
        () {
      final small44 =
          resolveGlassFaceOptics(LiquidGlassSettings.ios27Light, 44);
      final large160 =
          resolveGlassFaceOptics(LiquidGlassSettings.ios27Light, 160);

      expect(small44.isActive, isTrue);
      expect(small44.faceBlack, closeTo(0.40, 1e-4));
      expect(small44.faceWhite, closeTo(0.97, 1e-4));
      expect(small44.faceMaxLuma, closeTo(0.97, 1e-4));
      expect(small44.faceWhite, lessThanOrEqualTo(small44.faceMaxLuma));
      expect(small44.faceFillAlpha, closeTo(0.20, 1e-4));
      expect(small44.faceChroma, closeTo(1.20, 1e-4));
      expect(small44.bleedStrength, equals(0.0));

      final ios26Small =
          resolveGlassFaceOptics(LiquidGlassSettings.ios26Light, 44);
      expect(ios26Small.faceWhite, lessThanOrEqualTo(ios26Small.faceMaxLuma));

      expect(large160.bleedStrength, closeTo(0.50, 1e-4));
      expect(large160.bleedSign, equals(1.0));
    });

    test('iOS 26 dark darkens bright backdrops across small and large platters',
        () {
      final small44 = resolveGlassFaceOptics(LiquidGlassSettings.ios26Dark, 44);
      final large160 =
          resolveGlassFaceOptics(LiquidGlassSettings.ios26Dark, 160);

      expect(small44.isActive, isTrue);
      expect(small44.faceWhite, closeTo(0.84, 1e-4));
      expect(small44.faceFillAlpha, closeTo(-0.38, 1e-4));
      expect(large160.faceWhite, lessThan(small44.faceWhite));
      expect(large160.faceFillAlpha, lessThan(small44.faceFillAlpha));
      // Dark plateau settles by h = 104..120 pt (live iPhone 17 Pro iOS 26.0).
      final card120 =
          resolveGlassFaceOptics(LiquidGlassSettings.ios26Dark, 120);
      expect(card120.faceWhite, closeTo(large160.faceWhite, 1e-4));
      expect(card120.faceFillAlpha, closeTo(large160.faceFillAlpha, 1e-4));
    });

    test('disabled for custom, classic, clear, and GlassBodyMode.clear', () {
      for (final s in [
        const LiquidGlassSettings(),
        LiquidGlassSettings.classicLight,
        LiquidGlassSettings.classicDark,
        LiquidGlassSettings.ios26Clear,
        LiquidGlassSettings.ios27Clear,
        LiquidGlassSettings.ios27Dark.copyWith(sizeAdaptive: false),
        LiquidGlassSettings.ios27Dark.copyWith(bodyMode: GlassBodyMode.clear),
      ]) {
        final r = resolveGlassFaceOptics(s, 100);
        expect(r.isActive, isFalse);
      }
    });

    test('visibility dissolves face optics smoothly and frost quantizes to 0.5',
        () {
      final half = resolveGlassFaceOptics(
        LiquidGlassSettings.ios27Dark.copyWith(visibility: 0.5),
        160,
      );
      expect(half.faceBlack, closeTo(0.0625, 1e-4));
      expect(half.faceMaxLuma, closeTo(0.675, 1e-4));

      final full27 = resolveGlassFaceOptics(LiquidGlassSettings.ios27Dark, 100);
      expect(full27.effectiveFrostSigma,
          equals(LiquidGlassSettings.ios27Dark.effectiveFrost));

      final full26 = resolveGlassFaceOptics(LiquidGlassSettings.ios26Dark, 160);
      expect(full26.effectiveFrostSigma,
          greaterThan(LiquidGlassSettings.ios26Dark.effectiveFrost));
      expect((full26.effectiveFrostSigma * 2.0) % 1.0, equals(0.0));
    });

    test(
        'GlassModalSheet fade-to-zero and custom achromatic glassColor overrides disable/dissolve uFace cleanly',
        () {
      // Dormant / fully expanded GlassModalSheet zeroes frost/blur/thickness/alpha
      // without changing visibility — uFace MUST deactivate completely.
      final dormantSheet = LiquidGlassSettings.ios27Light.copyWith(
        glassColor: LiquidGlassSettings.ios27Light.glassColor.withValues(
          alpha: 0.0,
        ),
        blur: 0.0,
        frost: 0.0,
        thickness: 0.0,
        rimShade: 0.0,
        rimLight: 0.0,
      );
      expect(resolveGlassFaceOptics(dormantSheet, 160).isActive, isFalse);

      // Mid-fade GlassModalSheet scales glassColor.a by 0.5 -> face dissolves 50%.
      final halfFadedDark = LiquidGlassSettings.ios27Dark.copyWith(
        glassColor: LiquidGlassSettings.ios27Dark.glassColor.withValues(
          alpha: LiquidGlassSettings.ios27Dark.glassColor.a * 0.5,
        ),
        frost: LiquidGlassSettings.ios27Dark.frost * 0.5,
        rimShade: LiquidGlassSettings.ios27Dark.rimShade * 0.5,
      );
      final halfResolved = resolveGlassFaceOptics(halfFadedDark, 160);
      expect(halfResolved.isActive, isTrue);
      expect(halfResolved.faceBlack, closeTo(0.0625, 1e-3));
      expect(halfResolved.faceMaxLuma, closeTo(0.675, 1e-3));

      // Explicit custom achromatic override (e.g. higher alpha white or dark grey)
      // disables uFace so user's custom glassColor is never silently ignored.
      final customWhite = LiquidGlassSettings.ios27Light.copyWith(
        glassColor: const Color(0xE0FFFFFF),
      );
      expect(resolveGlassFaceOptics(customWhite, 100).isActive, isFalse);

      final customDark = LiquidGlassSettings.ios27Dark.copyWith(
        glassColor: const Color(0x99111111),
      );
      expect(resolveGlassFaceOptics(customDark, 100).isActive, isFalse);

      // Chromatic tint layered on top of an era preset keeps uFace active
      // (so applyGlassColorBracketed blends cleanly on top of glassFace).
      final chromaticTint = LiquidGlassSettings.ios27Dark.copyWith(
        glassColor: const Color(0x66007AFF),
      );
      expect(resolveGlassFaceOptics(chromaticTint, 100).isActive, isTrue);
    });
  });

  group('Phase 3 — Hoist host & premultiplied content-aware luma', () {
    testWidgets(
        'GlassBackdropHoistOptOut opts out of hoisting without leaving GlassBackdropGroup',
        (tester) async {
      BackdropKey? keyInside;
      bool? optedOut;
      await tester.pumpWidget(
        GlassBackdropGroup(
          child: GlassBackdropHoistOptOut(
            child: Builder(
              builder: (context) {
                keyInside = GlassBackdropGroup.keyOf(context);
                optedOut = GlassBackdropHoistOptOut.isOptedOut(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      expect(keyInside, isNotNull);
      expect(optedOut, isTrue);
    });
    testWidgets(
        'GlassBackdropHoistSlot attaches cleanly to RenderGlassBackdropGroupBoundary and cleans up on detach',
        (tester) async {
      await tester.pumpWidget(
        const GlassBackdropGroup(
          child: Stack(
            textDirection: TextDirection.ltr,
            children: [
              Positioned.fill(child: GlassBackdropHoistSlot()),
            ],
          ),
        ),
      );

      final boundary = tester.renderObject<RenderGlassBackdropGroupBoundary>(
        find.byType(GlassBackdropGroupBoundary),
      );
      expect(boundary.hasHoistHost, isTrue);
      expect(boundary.hoistedCount, equals(0));

      // Verify overlap tracking on boundary
      final layerA = OffsetLayer();
      final layerB = OffsetLayer();
      final tokenA = RenderConstrainedBox(
        additionalConstraints: const BoxConstraints(),
      );
      final tokenB = RenderConstrainedBox(
        additionalConstraints: const BoxConstraints(),
      );
      addTearDown(() {
        tokenA.dispose();
        tokenB.dispose();
      });

      boundary.setHoisted(tokenA, layerA, const Rect.fromLTWH(0, 0, 100, 44));
      expect(boundary.hoistedCount, equals(1));
      expect(
        boundary.overlapsOtherHoisted(
          tokenB,
          const Rect.fromLTWH(50, 0, 100, 44),
        ),
        isTrue,
      );
      expect(
        boundary.overlapsOtherHoisted(
          tokenB,
          const Rect.fromLTWH(0, 200, 100, 44),
        ),
        isFalse,
      );

      boundary.setHoisted(tokenB, layerB, const Rect.fromLTWH(0, 200, 100, 44));
      expect(boundary.hoistedCount, equals(2));

      boundary.removeHoisted(tokenA);
      expect(boundary.hoistedCount, equals(1));

      // Regression guard: repainting the hoist slot (e.g. when sibling body
      // content or scaffold state changes while a hoisted GlassTabBar sits
      // behind a clean RepaintBoundary) MUST preserve already-hoisted layers
      // rather than wiping them via PaintingContext.pushLayer.
      final slot = tester.renderObject<RenderGlassBackdropHoistSlot>(
        find.byType(GlassBackdropHoistSlot),
      );
      slot.markNeedsPaint();
      await tester.pump();
      expect(layerB.parent, isNotNull);
      expect(boundary.hoistedCount, equals(1));

      // Detaching removes all hoisted layers cleanly.
      await tester.pumpWidget(const SizedBox.shrink());
      expect(boundary.hasHoistHost, isFalse);
      expect(boundary.hoistedCount, equals(0));
    });

    test(
        'GlassContentAwareScope.computeVerdict composites premultiplied alpha accurately over background',
        () {
      // 2x2 semi-transparent white overlay: premultiplied rgba = (128,128,128,128)
      final rgba = Uint8List.fromList(
        List.generate(16, (_) => 128),
      );
      final cells = [const Rect.fromLTWH(0, 0, 2, 2)];

      // Over a white background: 0.5 + 1.0 * 0.5 = 1.0 -> stays light!
      final overWhite = GlassContentAwareScope.computeVerdict(
        rgba: rgba,
        width: 2,
        height: 2,
        cellRects: cells,
        current: Brightness.dark,
        lightToDarkThreshold: 0.6,
        darkToLightThreshold: 0.6,
        background: const Color(0xFFFFFFFF),
      );
      expect(overWhite, equals(Brightness.light));

      // Fully transparent pixel (0,0,0,0) over black -> votes dark.
      final transparent = Uint8List(16);
      final overBlack = GlassContentAwareScope.computeVerdict(
        rgba: transparent,
        width: 2,
        height: 2,
        cellRects: cells,
        current: Brightness.light,
        lightToDarkThreshold: 0.6,
        darkToLightThreshold: 0.6,
        background: const Color(0xFF000000),
      );
      expect(overBlack, equals(Brightness.dark));
    });

    testWidgets(
        'GlassContentAwareScope(sampleOnFrame: true) pauses on lifecycle pause and disposes cleanly',
        (tester) async {
      await tester.pumpWidget(
        const CupertinoApp(
          home: GlassContentAwareScope(
            sampleOnFrame: true,
            child: GlassContentAwareContent(
              child: ColoredBox(color: CupertinoColors.white),
            ),
          ),
        ),
      );

      final state = tester.state<GlassContentAwareScopeState>(
        find.byType(GlassContentAwareScope),
      );
      state.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(state.isScrollSamplingActive, isFalse);

      state.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await tester.pump();

      await tester.pumpWidget(const SizedBox.shrink());
    });

    test(
        'size-adaptive bevel thickness and large-platter shadow scaling follow CoreAnimation laws',
        () {
      // Preset-baseline adaptive paraxial surfaces follow live iOS 27
      // CoreAnimation inputInnerRefractionHeight = min(0.25 * h, 20.0) pt
      // (clamp(0.75 * h, 8.0, 60.0) in 3x-referenced thickness units):
      expect(
        resolveEffectiveGlassThickness(LiquidGlassSettings.ios27Light, 24),
        closeTo(18.0, 1e-4),
      );
      expect(
        resolveEffectiveGlassThickness(LiquidGlassSettings.ios26Light, 28),
        closeTo(21.0, 1e-4),
      );
      // Live iOS 26.0 CoreAnimation glassBackground:
      //   B = min(0.25 * h, 20.0) pt -> thickness = clamp(0.75 * h, 8, 60)
      //   A = min(0.80 * h, 60.0) pt via effectiveRefractScale
      //   sigma(h) = quantize(lerp(7/3, 7.0, (h - 48) / 112)) pt (2.5..7.0 pt)
      expect(
        resolveEffectiveGlassThickness(LiquidGlassSettings.ios26Light, 44),
        closeTo(33.0, 1e-4),
      );
      expect(
        resolveEffectiveGlassThickness(LiquidGlassSettings.ios26Dark, 62),
        closeTo(46.5, 1e-4),
      );
      expect(
        resolveEffectiveGlassThickness(LiquidGlassSettings.ios26Dark, 120),
        closeTo(60.0, 1e-4),
      );
      expect(
        resolveGlassFaceOptics(LiquidGlassSettings.ios26Dark, 62)
            .effectiveRefractScale,
        closeTo(3.2 / 1.92, 1e-4),
      );
      expect(
        resolveGlassFaceOptics(LiquidGlassSettings.ios26Dark, 120)
            .effectiveRefractScale,
        closeTo(3.0 / 1.92, 1e-4),
      );
      expect(
        resolveGlassFaceOptics(LiquidGlassSettings.ios26Dark, 44)
            .effectiveFrostSigma,
        closeTo(2.5, 1e-4),
      );
      expect(
        resolveGlassFaceOptics(LiquidGlassSettings.ios26Dark, 62)
            .effectiveFrostSigma,
        closeTo(3.0, 1e-4),
      );
      expect(
        resolveGlassFaceOptics(LiquidGlassSettings.ios26Dark, 120)
            .effectiveFrostSigma,
        closeTo(5.5, 1e-4),
      );
      expect(
        resolveGlassFaceOptics(LiquidGlassSettings.ios26Dark, 160)
            .effectiveFrostSigma,
        closeTo(7.0, 1e-4),
      );
      // iOS 27 adaptive paraxial presets follow live iOS 27 CoreAnimation
      // inputInnerRefractionHeight = min(0.25 * h, 20.0) pt.
      expect(
        resolveEffectiveGlassThickness(LiquidGlassSettings.ios27Light, 44),
        closeTo(33.0, 1e-4),
      );
      expect(
        resolveEffectiveGlassThickness(LiquidGlassSettings.ios27Light, 56),
        closeTo(42.0, 1e-4),
      );
      expect(
        resolveEffectiveGlassThickness(LiquidGlassSettings.ios27Light, 62),
        closeTo(46.5, 1e-4),
      );
      expect(
        resolveEffectiveGlassThickness(LiquidGlassSettings.ios27Dark, 80),
        closeTo(60.0, 1e-4),
      );
      expect(
        resolveEffectiveGlassThickness(LiquidGlassSettings.ios27Dark, 120),
        closeTo(60.0, 1e-4),
      );
      expect(
        resolveEffectiveGlassThickness(
          LiquidGlassSettings.ios27Light.copyWith(visibility: 0.5),
          62,
        ),
        closeTo(23.25, 1e-4),
      );

      // Explicit caller thickness overrides stay capped on compact pills
      // without scaling upward on taller controls.
      final customAdaptive =
          LiquidGlassSettings.ios27Light.copyWith(thickness: 20);
      expect(resolveEffectiveGlassThickness(customAdaptive, 62), equals(20.0));
      expect(resolveEffectiveGlassThickness(customAdaptive, 20), equals(15.0));

      // Non-size-adaptive presets stay bit-exact unchanged at all sizes.
      const custom = LiquidGlassSettings(thickness: 32);
      expect(resolveEffectiveGlassThickness(custom, 24), equals(32.0));
      expect(resolveEffectiveGlassThickness(custom, 62), equals(32.0));

      // Drop-shadow opacity stays 1.0 for controls <= 64 pt and attenuates to
      // 0.55 on large platters >= 160 pt.
      final small = resolveGlassFaceOptics(LiquidGlassSettings.ios27Light, 44);
      final mid = resolveGlassFaceOptics(LiquidGlassSettings.ios27Light, 112);
      final large = resolveGlassFaceOptics(LiquidGlassSettings.ios27Light, 160);
      expect(small.shadowOpacityScale, equals(1.0));
      expect(mid.shadowOpacityScale, closeTo(0.775, 1e-3));
      expect(large.shadowOpacityScale, closeTo(0.55, 1e-4));

      // CoreAnimation inner refraction amplitude A = min(0.50 * h, 60.0) pt:
      // 2.0 / 1.92 at h <= 80 pt, ramping to 3.0 / 1.92 at h >= 120 pt.
      expect(small.effectiveRefractScale, closeTo(2.0 / 1.92, 1e-4));
      expect(large.effectiveRefractScale, closeTo(3.0 / 1.92, 1e-4));
      expect(
        resolveGlassFaceOptics(const LiquidGlassSettings(), 62)
            .effectiveRefractScale,
        equals(1.0),
      );

      // Live iOS 27.0 CoreAnimation .clear dome refraction:
      //   B_clear = min(0.36 * h, 20.0) pt -> thickness = clamp(1.08 * h, 8, 60)
      //   A_clear = min(0.65 * h, 60.0) pt via effectiveRefractScale
      // Keeps uFace disabled (isActive == false) across all heights, honors
      // explicit overrides, and leaves ios26Clear untouched.
      const clearHeights = <(double h, double bPt, double aPt)>[
        (28, 10.08, 18.2),
        (34, 12.24, 22.1),
        (44, 15.84, 28.6),
        (50, 18.0, 32.5),
        (62, 20.0, 40.3),
        (120, 20.0, 60.0),
      ];
      for (final (h, expectedB, expectedA) in clearHeights) {
        final clearOptics =
            resolveGlassFaceOptics(LiquidGlassSettings.ios27Clear, h);
        expect(clearOptics.isActive, isFalse, reason: 'h=$h');
        expect(
          clearOptics.effectiveThickness,
          closeTo(expectedB * 3.0, 1e-4),
          reason: 'h=$h thickness',
        );
        expect(
          resolveEffectiveGlassThickness(LiquidGlassSettings.ios27Clear, h),
          closeTo(expectedB * 3.0, 1e-4),
          reason: 'h=$h synchronized thickness',
        );
        final resolvedA = clearOptics.effectiveRefractScale *
            2.24 *
            (clearOptics.effectiveThickness / 3.0);
        expect(resolvedA, closeTo(expectedA, 1e-3), reason: 'h=$h amplitude');
      }
      expect(
        resolveEffectiveGlassThickness(
          LiquidGlassSettings.ios27Clear.copyWith(visibility: 0.5),
          50,
        ),
        closeTo(27.0, 1e-4),
      );
      final customClearThickness =
          LiquidGlassSettings.ios27Clear.copyWith(thickness: 24);
      expect(
        resolveEffectiveGlassThickness(customClearThickness, 62),
        equals(24.0),
      );
      expect(
        resolveGlassFaceOptics(customClearThickness, 62).effectiveRefractScale,
        equals(1.0),
      );
      final nonAdaptiveClear =
          LiquidGlassSettings.ios27Clear.copyWith(sizeAdaptive: false);
      expect(
          resolveEffectiveGlassThickness(nonAdaptiveClear, 28), equals(40.0));
      expect(
        resolveGlassFaceOptics(nonAdaptiveClear, 28).effectiveRefractScale,
        equals(1.0),
      );
      expect(LiquidGlassSettings.ios26Clear.sizeAdaptive, isFalse);
      expect(
        resolveEffectiveGlassThickness(LiquidGlassSettings.ios26Clear, 62),
        equals(28.0),
      );
      expect(
        resolveGlassFaceOptics(LiquidGlassSettings.ios26Clear, 62)
            .effectiveRefractScale,
        equals(1.0),
      );

      // iOS 27 live CoreAnimation frost calibration: 8 pt blur fill radius,
      // 0.50 cloud opacity in both light and dark for controls <= 64 pt
      // (buttons & tab bars), ramping smoothly to 1.0 on large platters
      // (160 pt) so large cards unlock zero-FrostRows single-pass frost, while
      // explicit overrides pass through untouched.
      // iOS 26 presets resolve to 1.0 (single-pass full-shape frost).
      expect(LiquidGlassSettings.ios27Light.frost, equals(8.0));
      expect(LiquidGlassSettings.ios27Light.frostOpacity, equals(0.50));
      expect(LiquidGlassSettings.ios27Dark.frost, equals(8.0));
      expect(LiquidGlassSettings.ios27Dark.frostOpacity, equals(0.50));

      final tabBarLight =
          resolveGlassFaceOptics(LiquidGlassSettings.ios27Light, 62);
      final tabBarDark =
          resolveGlassFaceOptics(LiquidGlassSettings.ios27Dark, 62);
      final ios26SmallLight =
          resolveGlassFaceOptics(LiquidGlassSettings.ios26Light, 44);
      final ios26LargeDark =
          resolveGlassFaceOptics(LiquidGlassSettings.ios26Dark, 160);
      final ios26CustomOpacity = resolveGlassFaceOptics(
        LiquidGlassSettings.ios26Light.copyWith(frostOpacity: 0.5),
        44,
      );
      final overlayPlatter = resolveGlassFaceOptics(
        LiquidGlassSettings.ios27Light.copyWith(frostOpacity: 1.0),
        160,
      );
      expect(tabBarLight.effectiveFrostOpacity, closeTo(0.50, 1e-4));
      expect(tabBarDark.effectiveFrostOpacity, closeTo(0.50, 1e-4));
      expect(tabBarLight.effectiveThickness, closeTo(46.5, 1e-4));
      expect(tabBarDark.effectiveThickness, closeTo(46.5, 1e-4));
      expect(tabBarLight.effectiveRefractScale, closeTo(2.0 / 1.92, 1e-4));
      expect(mid.effectiveFrostOpacity, closeTo(0.75, 1e-4));
      expect(large.effectiveFrostOpacity, equals(1.0));
      expect(ios26SmallLight.effectiveFrostOpacity, equals(1.0));
      expect(ios26LargeDark.effectiveFrostOpacity, equals(1.0));
      expect(ios26CustomOpacity.effectiveFrostOpacity, closeTo(0.50, 1e-4));
      expect(overlayPlatter.effectiveFrostOpacity, equals(1.0));
    });

    test(
        'shaders apply uFace.z maxLumaSDR cap before uFace.w fill mix to avoid '
        'flat-clipping light-mode text and card edges', () {
      for (final path in [
        'shaders/liquid_glass_render.frag',
        'shaders/lightweight_glass.frag',
      ]) {
        final src = File(path).readAsStringSync();
        final capIdx = src.indexOf('if (uFace.z > 0.001 && outL > uFace.z)');
        final fillIdx = src.indexOf('if (uFace.w > 0.001)');
        expect(capIdx, isNonNegative, reason: '$path missing maxLumaSDR cap');
        expect(fillIdx, isNonNegative, reason: '$path missing face fill mix');
        expect(
          capIdx,
          lessThan(fillIdx),
          reason: '$path must cap maxLumaSDR before adding white faceFillAlpha',
        );
        final quadIdx = src.indexOf('if (uFace.y > 1.0001)');
        final mixIdx = src.indexOf('mix(1.0, uFace.z, faceL)');
        expect(quadIdx, isNonNegative, reason: '$path missing dark roll-off');
        expect(mixIdx, isNonNegative, reason: '$path missing quadratic term');
        expect(
          quadIdx,
          lessThan(fillIdx),
          reason: '$path must apply quadratic roll-off before faceFillAlpha',
        );
      }

      // CoreAnimation blurFill directional Lighten (Light mode 0.90) / Darken
      // (Dark mode 0.75) suppresses dark-on-light text clutter without muting
      // colorful cards or bright rim refractions.
      final renderSrc =
          File('shaders/liquid_glass_render.frag').readAsStringSync();
      expect(
        renderSrc,
        contains(
          'vec3 dirTarget = k > 0.0 ? max(normalFill, cloud) : min(normalFill, cloud);',
        ),
      );
      expect(renderSrc, contains('mix(normalFill, dirTarget, dirStrength)'));
    });

    testWidgets(
        'GlassBackdropGroup.hoisted mounts hoist slot and isolates backdrop from overlay',
        (tester) async {
      BackdropKey? backdropKeyInBackdrop;
      BackdropKey? backdropKeyInOverlay;

      await tester.pumpWidget(
        CupertinoApp(
          home: GlassBackdropGroup.hoisted(
            backdrop: Builder(
              builder: (context) {
                backdropKeyInBackdrop = GlassBackdropGroup.keyOf(context);
                return const ColoredBox(color: CupertinoColors.white);
              },
            ),
            overlay: Align(
              alignment: Alignment.bottomCenter,
              child: Builder(
                builder: (context) {
                  backdropKeyInOverlay = GlassBackdropGroup.keyOf(context);
                  return const SizedBox(width: 120, height: 44);
                },
              ),
            ),
          ),
        ),
      );

      expect(backdropKeyInBackdrop, isNull);
      expect(backdropKeyInOverlay, isNotNull);

      final boundary = tester.renderObject<RenderGlassBackdropGroupBoundary>(
        find.byType(GlassBackdropGroupBoundary),
      );
      expect(boundary.hasHoistHost, isTrue);

      // Toggling enabled false preserves overlay element state (no remount).
      final overlayElementBefore = tester.element(find.byType(Align));
      await tester.pumpWidget(
        CupertinoApp(
          home: GlassBackdropGroup.hoisted(
            enabled: false,
            backdrop: const ColoredBox(color: CupertinoColors.white),
            overlay: const Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(width: 120, height: 44),
            ),
          ),
        ),
      );
      expect(
        identical(tester.element(find.byType(Align)), overlayElementBefore),
        isTrue,
      );
      expect(boundary.hasHoistHost, isFalse);
    });

    testWidgets(
        'PR 2 native iOS 26/27 control metrics and primaryColor tab tinting',
        (tester) async {
      // Default control metrics match native iOS 26 / iOS 27 UIKit.
      final sw = GlassSwitch(value: true, onChanged: (_) {});
      expect(sw.width, equals(63.0));
      expect(sw.height, equals(28.0));

      final tabBar = GlassTabBar.bottom(
        tabs: const [
          GlassTab(label: 'Home', icon: Icon(CupertinoIcons.home)),
          GlassTab(label: 'Search', icon: Icon(CupertinoIcons.search)),
        ],
        selectedIndex: 0,
        onTabSelected: (_) {},
      );
      expect(tabBar.barHeight, equals(62.0));
      expect(tabBar.horizontalPadding, equals(21.0));

      final extra = GlassTabBarExtraButton(
        icon: const Icon(CupertinoIcons.add),
        label: 'Add',
        onTap: () {},
      );
      expect(extra.size, equals(62.0));
      expect(extra.menuWidth, equals(250.0));

      final menu = GlassMenu(
        trigger: const SizedBox(width: 44, height: 44),
        items: [GlassMenuItem(title: 'Copy', onTap: () {})],
      );
      expect(menu.menuWidth, equals(250.0));

      final sheet = GlassModalSheet(child: const SizedBox());
      expect(sheet.halfSize, equals(0.525));
      expect(sheet.showDragIndicator, isTrue);

      // GlassTabBar active tab tints icon & label with primaryColor on ios27/ios26,
      // stays monochrome on classic, and respects explicit selectedIconColor.
      const customBlue = Color(0xFF007AFF);

      Future<Color?> resolveSelectedIconColor({
        required GlassThemeData glassTheme,
        Color? explicitSelectedColor,
      }) async {
        await tester.pumpWidget(
          CupertinoApp(
            theme: const CupertinoThemeData(
              brightness: Brightness.light,
              primaryColor: customBlue,
            ),
            home: GlassTheme(
              data: glassTheme,
              child: GlassTabBar.bottom(
                tabs: const [
                  GlassTab(label: 'Home', icon: Icon(CupertinoIcons.home)),
                  GlassTab(label: 'Search', icon: Icon(CupertinoIcons.search)),
                ],
                selectedIndex: 0,
                selectedIconColor: explicitSelectedColor,
                onTabSelected: (_) {},
                quality: GlassQuality.minimal,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final iconTheme = tester.widget<IconTheme>(
          find
              .ancestor(
                of: find.byIcon(CupertinoIcons.home).last,
                matching: find.byType(IconTheme),
              )
              .first,
        );
        return iconTheme.data.color;
      }

      expect(
        await resolveSelectedIconColor(
          glassTheme: const GlassThemeData.ios27(),
        ),
        equals(customBlue),
      );
      expect(
        await resolveSelectedIconColor(
          glassTheme: const GlassThemeData.ios26(),
        ),
        equals(customBlue),
      );
      expect(
        await resolveSelectedIconColor(
          glassTheme: const GlassThemeData.classic(),
        ),
        isNot(equals(customBlue)),
      );
      const overrideColor = Color(0xFFFF3B30);
      expect(
        await resolveSelectedIconColor(
          glassTheme: const GlassThemeData.ios27(),
          explicitSelectedColor: overrideColor,
        ),
        equals(overrideColor),
      );
    });

    testWidgets(
      'iOS 27 light glass preserves faint grey text ghost over white page '
      'instead of flat-clipping (#588)',
      skip: !ui.ImageFilter.isShaderFilterSupported,
      (tester) async {
        tester.view.devicePixelRatio = 3;
        tester.view.physicalSize = const Size(900, 600);
        addTearDown(tester.view.reset);
        await tester.runAsync(
          () => LiquidGlassWidgets.initialize(
            enablePerformanceMonitor: false,
            warmUpMode: GlassWarmUpMode.always,
          ),
        );

        final boundaryKey = GlobalKey();
        await tester.pumpWidget(
          CupertinoApp(
            theme: const CupertinoThemeData(brightness: Brightness.light),
            home: RepaintBoundary(
              key: boundaryKey,
              child: ColoredBox(
                color: const Color(0xFFFFFFFF),
                child: Stack(
                  children: [
                    // Left half of capsule sits over pure white; right half
                    // sits over iOS secondary grey (#8E8E93) horizontal bars
                    // mimicking 17 pt text strokes on a white Notes page.
                    Positioned(
                      left: 160,
                      top: 100,
                      width: 120,
                      height: 48,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          ColoredBox(
                            color: Color(0xFF8E8E93),
                            child: SizedBox(width: 120, height: 3),
                          ),
                          SizedBox(height: 6),
                          ColoredBox(
                            color: Color(0xFF8E8E93),
                            child: SizedBox(width: 120, height: 3),
                          ),
                        ],
                      ),
                    ),
                    const Positioned(
                      left: 20,
                      top: 100,
                      width: 260,
                      height: 48,
                      child: GlassContainer(
                        useOwnLayer: true,
                        quality: GlassQuality.premium,
                        settings: LiquidGlassSettings.ios27Light,
                        shape: LiquidRoundedSuperellipse(borderRadius: 24),
                        child: SizedBox.expand(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final boundary = boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final image =
            await tester.runAsync(() => boundary.toImage(pixelRatio: 3));
        final bytes = await tester.runAsync(
          () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
        );
        addTearDown(() => image?.dispose());

        final data = bytes!.buffer.asUint8List();
        final width = image!.width;
        int lumaAt(int lx, int ly) {
          final px = lx * 3;
          final py = ly * 3;
          final i = (py * width + px) * 4;
          return ((0.2126 * data[i] +
                  0.7152 * data[i + 1] +
                  0.0722 * data[i + 2]))
              .round();
        }

        // Sample interior white-backed half (x=80, y=124) vs darkest pixel
        // over the grey stroke band (x=220, y=116..132).
        final bgLuma = lumaAt(80, 124);
        var minStrokeLuma = 255;
        for (var y = 116; y <= 132; y++) {
          final l = lumaAt(220, y);
          if (l < minStrokeLuma) minStrokeLuma = l;
        }
        // White background behind light glass stays luminous (~249/255) and
        // grey strokes keep a visible faint ghost (> 3/255 contrast) instead
        // of flat-clipping to a single uniform 243/255 colour.
        expect(bgLuma, inInclusiveRange(244, 253));
        expect(
          bgLuma - minStrokeLuma,
          greaterThanOrEqualTo(4),
          reason: 'Expected faint ghost contrast over grey stroke '
              '(bg=$bgLuma, stroke=$minStrokeLuma)',
        );
      },
    );

    testWidgets(
      'iOS 27 dark glass applies extended-range per-pixel quadratic roll-off '
      'on split grey and saturated coral backdrops',
      skip: !ui.ImageFilter.isShaderFilterSupported,
      (tester) async {
        tester.view.devicePixelRatio = 3;
        tester.view.physicalSize = const Size(1200, 1260);
        addTearDown(tester.view.reset);
        await tester.runAsync(
          () => LiquidGlassWidgets.initialize(
            enablePerformanceMonitor: false,
            warmUpMode: GlassWarmUpMode.always,
          ),
        );

        Future<(int, int, int) Function(int, int)> pumpAndCapture(
          Widget child,
        ) async {
          final boundaryKey = GlobalKey();
          await tester.pumpWidget(
            CupertinoApp(
              theme: const CupertinoThemeData(brightness: Brightness.dark),
              home: RepaintBoundary(key: boundaryKey, child: child),
            ),
          );
          await tester.pumpAndSettle();
          final boundary = boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final image =
              await tester.runAsync(() => boundary.toImage(pixelRatio: 3));
          final bytes = await tester.runAsync(
            () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
          );
          addTearDown(() => image?.dispose());
          final data = bytes!.buffer.asUint8List();
          final width = image!.width;
          return (int lx, int ly) {
            final i = ((ly * 3) * width + (lx * 3)) * 4;
            return (data[i], data[i + 1], data[i + 2]);
          };
        }

        // 4 equal 100 pt vertical bands: black (0), mid (128), peak (191), white (255).
        final rgbSplit = await pumpAndCapture(
          const Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: ColoredBox(color: Color(0xFF000000))),
                    Expanded(child: ColoredBox(color: Color(0xFF808080))),
                    Expanded(child: ColoredBox(color: Color(0xFFBFBFBF))),
                    Expanded(child: ColoredBox(color: Color(0xFFFFFFFF))),
                  ],
                ),
              ),
              Positioned(
                left: 10,
                top: 24,
                width: 380,
                height: 44,
                child: GlassContainer(
                  useOwnLayer: true,
                  quality: GlassQuality.premium,
                  settings: LiquidGlassSettings.ios27Dark,
                  shape: LiquidRoundedSuperellipse(borderRadius: 22),
                  child: SizedBox.expand(),
                ),
              ),
              Positioned(
                left: 10,
                top: 96,
                width: 380,
                height: 120,
                child: GlassContainer(
                  useOwnLayer: true,
                  quality: GlassQuality.premium,
                  settings: LiquidGlassSettings.ios27Dark,
                  shape: LiquidRoundedSuperellipse(borderRadius: 32),
                  child: SizedBox.expand(),
                ),
              ),
              Positioned(
                left: 10,
                top: 244,
                width: 380,
                height: 120,
                child: GlassContainer(
                  useOwnLayer: true,
                  quality: GlassQuality.standard,
                  settings: LiquidGlassSettings.ios27Dark,
                  shape: LiquidRoundedSuperellipse(borderRadius: 32),
                  child: SizedBox.expand(),
                ),
              ),
            ],
          ),
        );

        // h = 44 pt (maxLuma = 0.60): expected 32, 134, 166, 185.
        expect(rgbSplit(56, 46).$1, inInclusiveRange(29, 36));
        expect(rgbSplit(150, 46).$1, inInclusiveRange(130, 138));
        expect(rgbSplit(250, 46).$1, inInclusiveRange(162, 170));
        expect(rgbSplit(344, 46).$1, inInclusiveRange(181, 189));

        // h = 120 pt premium (maxLuma = 0.35): expected 32, 118, 130, 121.
        final p120Black = rgbSplit(56, 156).$1;
        final p120Mid = rgbSplit(150, 156).$1;
        final p120Peak = rgbSplit(250, 156).$1;
        final p120White = rgbSplit(344, 156).$1;
        expect(p120Black, inInclusiveRange(29, 36));
        expect(p120Mid, inInclusiveRange(114, 122));
        expect(p120Peak, inInclusiveRange(126, 134));
        expect(p120White, inInclusiveRange(117, 125));
        expect(p120Peak, greaterThan(p120White));

        // h = 120 pt standalone standard (no backgroundKey → PATH B linear
        // premultiplied dark smoke) retains its 0.60..0.35 uFace.z calibration
        // (~31 over black, ~145 over white).
        expect(rgbSplit(56, 304).$1, inInclusiveRange(25, 38));
        expect(rgbSplit(344, 304).$1, inInclusiveRange(135, 158));

        // Saturated coral (235, 117, 97) stays extended-range before roll-off
        // scaling (~209, 100, 82 rather than pre-clamped ~179 red).
        final rgbCoral = await pumpAndCapture(
          const ColoredBox(
            color: Color.fromARGB(255, 235, 117, 97),
            child: Stack(
              children: [
                Positioned(
                  left: 10,
                  top: 96,
                  width: 380,
                  height: 120,
                  child: GlassContainer(
                    useOwnLayer: true,
                    quality: GlassQuality.premium,
                    settings: LiquidGlassSettings.ios27Dark,
                    shape: LiquidRoundedSuperellipse(borderRadius: 32),
                    child: SizedBox.expand(),
                  ),
                ),
              ],
            ),
          ),
        );
        final (cr, cg, cb) = rgbCoral(200, 156);
        expect(cr, inInclusiveRange(203, 214));
        expect(cg, inInclusiveRange(95, 105));
        expect(cb, inInclusiveRange(77, 87));

        // Backdrop-sampled LightweightLiquidGlass (PATH A, backgroundKey set)
        // executes the matching per-pixel quadratic roll-off in
        // shaders/lightweight_glass.frag on h = 120 pt.
        final pathABgKey = GlobalKey();
        final pathABoundaryKey = GlobalKey();
        await tester.pumpWidget(
          CupertinoApp(
            theme: const CupertinoThemeData(brightness: Brightness.dark),
            home: RepaintBoundary(
              key: pathABoundaryKey,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(
                      key: pathABgKey,
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: ColoredBox(color: Color(0xFF000000))),
                          Expanded(child: ColoredBox(color: Color(0xFF808080))),
                          Expanded(child: ColoredBox(color: Color(0xFFBFBFBF))),
                          Expanded(child: ColoredBox(color: Color(0xFFFFFFFF))),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    top: 96,
                    width: 380,
                    height: 120,
                    child: LightweightLiquidGlass(
                      backgroundKey: pathABgKey,
                      settings: LiquidGlassSettings.ios27Dark,
                      shape: const LiquidRoundedSuperellipse(borderRadius: 32),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        // Wait (bounded, up to 500 ms) for LightweightLiquidGlass's async
        // RepaintBoundary capture to complete on loaded CI runners before
        // asserting PATH A pixels.
        final pathABoundary = pathABoundaryKey.currentContext!
            .findRenderObject()! as RenderRepaintBoundary;
        var lwBlack = 0;
        var lwMid = 0;
        var lwPeak = 0;
        var lwWhite = 0;
        for (var attempt = 0; attempt < 10; attempt++) {
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
          final pathAImg =
              await tester.runAsync(() => pathABoundary.toImage(pixelRatio: 3));
          try {
            final pathABytes = await tester.runAsync(
              () => pathAImg!.toByteData(format: ui.ImageByteFormat.rawRgba),
            );
            final pData = pathABytes!.buffer.asUint8List();
            final pWidth = pathAImg!.width;
            int pathAR(int lx, int ly) =>
                pData[((ly * 3) * pWidth + (lx * 3)) * 4];
            lwBlack = pathAR(56, 156);
            lwMid = pathAR(150, 156);
            lwPeak = pathAR(250, 156);
            lwWhite = pathAR(344, 156);
            if (lwPeak > lwWhite) break;
          } finally {
            pathAImg?.dispose();
          }
        }
        expect(lwBlack, inInclusiveRange(29, 36));
        expect(lwMid, inInclusiveRange(114, 122));
        expect(lwPeak, inInclusiveRange(126, 134));
        expect(lwWhite, inInclusiveRange(117, 125));
        expect(lwPeak, greaterThan(lwWhite));
      },
    );
  });
}

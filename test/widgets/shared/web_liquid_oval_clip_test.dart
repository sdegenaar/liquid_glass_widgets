import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/widgets/shared/oval_clip_policy.dart';

void main() {
  const settingsWithBlurAndShadow = LiquidGlassSettings(
    blur: 8,
    thickness: 16,
    shadowElevation: 1.0,
  );

  Widget wrap(Widget child) {
    return CupertinoApp(
      theme: const CupertinoThemeData(brightness: Brightness.light),
      home: GlassTheme(
        data: const GlassThemeData(brightness: Brightness.light),
        child: Center(child: child),
      ),
    );
  }

  tearDown(() {
    debugOverrideWebOvalClip = null;
  });

  group('Web CanvasKit LiquidOval clipping (useWebOvalClip == true)', () {
    setUp(() {
      debugOverrideWebOvalClip = true;
    });

    testWidgets(
        'AdaptiveGlass minimal LiquidOval clips with ClipOval and casts OvalBorder shadow',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          const SizedBox(
            width: 80,
            height: 80,
            child: AdaptiveGlass(
              shape: LiquidOval(),
              settings: settingsWithBlurAndShadow,
              quality: GlassQuality.minimal,
              child: SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(ClipOval), findsWidgets);
      expect(find.byType(ClipRRect), findsNothing);

      final shapeShadowBoxes = find.byWidgetPredicate((widget) {
        if (widget is! DecoratedBox) return false;
        final decoration = widget.decoration;
        return decoration is ShapeDecoration &&
            decoration.shape is OvalBorder &&
            decoration.shadows != null &&
            decoration.shadows!.isNotEmpty;
      });
      expect(shapeShadowBoxes, findsOneWidget);

      final oversizedRadiusBoxes = find.byWidgetPredicate((widget) {
        if (widget is! DecoratedBox) return false;
        final decoration = widget.decoration;
        return decoration is BoxDecoration &&
            decoration.borderRadius ==
                BorderRadius.circular(GlassDefaults.capsuleRadius);
      });
      expect(oversizedRadiusBoxes, findsNothing);
    });

    testWidgets(
        'AdaptiveGlass platformViewBackdrop LiquidOval uses ClipOval on web instead of ClipRRect(9999)',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          const SizedBox(
            width: 120,
            height: 60,
            child: AdaptiveGlass(
              shape: LiquidOval(),
              settings: settingsWithBlurAndShadow,
              quality: GlassQuality.standard,
              platformViewBackdrop: true,
              child: SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(ClipOval), findsWidgets);
      expect(find.byType(ClipRRect), findsNothing);
    });

    testWidgets('LightweightLiquidGlass LiquidOval clips with ClipOval on web',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          const SizedBox(
            width: 80,
            height: 80,
            child: LightweightLiquidGlass(
              shape: LiquidOval(),
              settings: settingsWithBlurAndShadow,
              child: SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(ClipOval), findsOneWidget);
      expect(find.byType(ClipRRect), findsNothing);
      expect(find.byType(ClipPath), findsNothing);
    });

    testWidgets('non-oval shapes keep existing clipping on web',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          const SizedBox(
            width: 100,
            height: 60,
            child: AdaptiveGlass(
              shape: LiquidRoundedSuperellipse(borderRadius: 16),
              settings: settingsWithBlurAndShadow,
              quality: GlassQuality.minimal,
              child: SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(ClipOval), findsNothing);
      expect(find.byType(ClipRSuperellipse), findsWidgets);
    });
  });

  group('Off-web LiquidOval clipping preserves Flutter #177551 workaround', () {
    setUp(() {
      debugOverrideWebOvalClip = false;
    });

    testWidgets(
        'AdaptiveGlass platformViewBackdrop LiquidOval retains ClipRRect(9999) off-web',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          const SizedBox(
            width: 80,
            height: 80,
            child: AdaptiveGlass(
              shape: LiquidOval(),
              settings: settingsWithBlurAndShadow,
              quality: GlassQuality.minimal,
              platformViewBackdrop: true,
              child: SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(ClipOval), findsNothing);
      final clipRRects = tester.widgetList<ClipRRect>(find.byType(ClipRRect));
      expect(clipRRects, isNotEmpty);
      expect(
        clipRRects.first.borderRadius,
        BorderRadius.circular(GlassDefaults.capsuleRadius),
      );
    });

    testWidgets(
        'AdaptiveGlass non-PlatformView LiquidOval retains ClipPath and BoxDecoration shadow off-web',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          const SizedBox(
            width: 80,
            height: 80,
            child: AdaptiveGlass(
              shape: LiquidOval(),
              settings: settingsWithBlurAndShadow,
              quality: GlassQuality.minimal,
              child: SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(ClipOval), findsNothing);
      expect(find.byType(ClipPath), findsWidgets);
      final boxShadowBoxes = find.byWidgetPredicate((widget) {
        if (widget is! DecoratedBox) return false;
        final decoration = widget.decoration;
        return decoration is BoxDecoration &&
            decoration.boxShadow != null &&
            decoration.boxShadow!.isNotEmpty;
      });
      expect(boxShadowBoxes, findsOneWidget);
    });

    testWidgets('LightweightLiquidGlass LiquidOval retains ClipPath off-web',
        (tester) async {
      await tester.pumpWidget(
        wrap(
          const SizedBox(
            width: 80,
            height: 80,
            child: LightweightLiquidGlass(
              shape: LiquidOval(),
              settings: settingsWithBlurAndShadow,
              child: SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(ClipOval), findsNothing);
      expect(find.byType(ClipPath), findsOneWidget);
    });
  });

  testWidgets('default policy tracks compile-time kIsWeb without override',
      (tester) async {
    expect(debugOverrideWebOvalClip, isNull);
    expect(useWebOvalClip, kIsWeb);

    await tester.pumpWidget(
      wrap(
        const SizedBox(
          width: 80,
          height: 80,
          child: AdaptiveGlass(
            shape: LiquidOval(),
            settings: settingsWithBlurAndShadow,
            quality: GlassQuality.minimal,
            platformViewBackdrop: true,
            child: SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pump();

    if (kIsWeb) {
      expect(find.byType(ClipOval), findsWidgets);
      expect(find.byType(ClipRRect), findsNothing);
    } else {
      expect(find.byType(ClipOval), findsNothing);
      expect(find.byType(ClipRRect), findsWidgets);
    }
  });
}

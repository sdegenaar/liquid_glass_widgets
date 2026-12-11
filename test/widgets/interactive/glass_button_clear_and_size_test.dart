import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

Widget _wrap({
  required Widget child,
  Brightness brightness = Brightness.light,
  GlassStyle style = GlassStyle.ios27,
  Locale locale = const Locale('en'),
  bool avoidsRefraction = false,
}) {
  Widget content = AdaptiveLiquidGlassLayer(
    settings: LiquidGlassSettings.ios27Light,
    child: Center(child: child),
  );
  if (avoidsRefraction) {
    content = InheritedLiquidGlass(
      settings: LiquidGlassSettings.ios27Light,
      avoidsRefraction: true,
      child: Center(child: child),
    );
  }
  return CupertinoApp(
    theme: CupertinoThemeData(brightness: brightness),
    home: Builder(
      builder: (context) => Localizations.override(
        context: context,
        locale: locale,
        child: GlassTheme(
          data: GlassThemeData(brightness: brightness, style: style),
          child: CupertinoPageScaffold(child: content),
        ),
      ),
    ),
  );
}

void main() {
  group('GlassButtonStyle.clear', () {
    testWidgets(
      'resolves appearance-invariant ios27Clear in light and dark mode and '
      'ios26Clear under GlassStyle.ios26 with automatic own-layer isolation',
      (tester) async {
        final cases = <({
          Brightness brightness,
          GlassStyle style,
          LiquidGlassSettings expected,
        })>[
          (
            brightness: Brightness.light,
            style: GlassStyle.ios27,
            expected: LiquidGlassSettings.ios27Clear,
          ),
          (
            brightness: Brightness.dark,
            style: GlassStyle.ios27,
            expected: LiquidGlassSettings.ios27Clear,
          ),
          (
            brightness: Brightness.light,
            style: GlassStyle.ios26,
            expected: LiquidGlassSettings.ios26Clear,
          ),
          (
            brightness: Brightness.dark,
            style: GlassStyle.ios26,
            expected: LiquidGlassSettings.ios26Clear,
          ),
        ];

        for (final c in cases) {
          await tester.pumpWidget(
            _wrap(
              brightness: c.brightness,
              style: c.style,
              child: GlassButton.custom(
                style: GlassButtonStyle.clear,
                size: GlassButtonSize.medium,
                onTap: () {},
                child: const Text('Clear'),
              ),
            ),
          );
          final glass = tester.widget<AdaptiveGlass>(
            find.byType(AdaptiveGlass),
          );
          expect(
            glass.settings,
            equals(c.expected),
            reason: '${c.style} ${c.brightness}',
          );
          expect(
            glass.useOwnLayer,
            isTrue,
            reason:
                '${c.style} ${c.brightness}: clear button inside a grouped layer '
                'must isolate onto its own layer so frosted settings do not override it.',
          );
        }
      },
    );

    testWidgets(
      'stays on vibrancy fast-path (useOwnLayer: false) when avoidsRefraction is true',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            avoidsRefraction: true,
            child: GlassButton(
              icon: const Icon(CupertinoIcons.plus),
              style: GlassButtonStyle.clear,
              size: GlassButtonSize.medium,
              onTap: () {},
            ),
          ),
        );
        final glass = tester.widget<AdaptiveGlass>(find.byType(AdaptiveGlass));
        expect(glass.settings, equals(LiquidGlassSettings.ios27Clear));
        expect(glass.useOwnLayer, isFalse);
      },
    );

    testWidgets(
      'honors explicit settings override and applies tintColor over clear optics',
      (tester) async {
        const custom =
            LiquidGlassSettings(blur: 3.5, frost: 0.0, thickness: 20);
        await tester.pumpWidget(
          _wrap(
            child: GlassButton.custom(
              style: GlassButtonStyle.clear,
              settings: custom,
              onTap: () {},
              child: const Text('Override'),
            ),
          ),
        );
        expect(
          tester.widget<AdaptiveGlass>(find.byType(AdaptiveGlass)).settings,
          equals(custom),
        );

        await tester.pumpWidget(
          _wrap(
            child: GlassButton.custom(
              style: GlassButtonStyle.clear,
              tintColor: CupertinoColors.systemBlue,
              onTap: () {},
              child: const Text('Tinted'),
            ),
          ),
        );
        final tinted =
            tester.widget<AdaptiveGlass>(find.byType(AdaptiveGlass)).settings;
        expect(tinted.blur, closeTo(LiquidGlassSettings.ios27Clear.blur, 1e-6));
        expect(tinted.frost, equals(0.0));
        expect(tinted.bodyMode, equals(GlassBodyMode.clear));
        expect(tinted.glassColor.a, closeTo(0.24, 0.01));

        // Disabled tinted clear button attenuates tint alpha by half and blocks tap.
        var tapped = false;
        await tester.pumpWidget(
          _wrap(
            child: GlassButton.custom(
              style: GlassButtonStyle.clear,
              tintColor: CupertinoColors.systemBlue,
              enabled: false,
              onTap: () => tapped = true,
              child: const Text('Disabled'),
            ),
          ),
        );
        final disabled =
            tester.widget<AdaptiveGlass>(find.byType(AdaptiveGlass)).settings;
        expect(disabled.glassColor.a, closeTo(0.12, 0.01));
        await tester.tap(find.text('Disabled'));
        expect(tapped, isFalse);
      },
    );

    testWidgets(
      'renders subtle translucent fill in GlassSurfaceStyle.solid mode and honors color override',
      (tester) async {
        for (final entry in <({Brightness brightness, Color expected})>[
          (brightness: Brightness.light, expected: const Color(0x0D000000)),
          (brightness: Brightness.dark, expected: const Color(0x14FFFFFF)),
        ]) {
          await tester.pumpWidget(
            _wrap(
              brightness: entry.brightness,
              child: GlassButton.custom(
                style: GlassButtonStyle.clear,
                surfaceStyle: GlassSurfaceStyle.solid,
                size: GlassButtonSize.medium,
                onTap: () {},
                child: const Text('Solid Clear'),
              ),
            ),
          );
          expect(find.byType(AdaptiveGlass), findsNothing);
          final shapeBoxFinder = find.descendant(
            of: find.byType(GlassButton),
            matching: find.byWidgetPredicate(
              (w) => w is DecoratedBox && w.decoration is ShapeDecoration,
            ),
          );
          final box = tester.widget<DecoratedBox>(shapeBoxFinder);
          final decoration = box.decoration as ShapeDecoration;
          expect(decoration.color, equals(entry.expected));
        }

        const explicit = Color(0x33FF3B30);
        await tester.pumpWidget(
          _wrap(
            child: GlassButton.custom(
              style: GlassButtonStyle.clear,
              surfaceStyle: GlassSurfaceStyle.solid,
              color: explicit,
              onTap: () {},
              child: const Text('Custom Solid'),
            ),
          ),
        );
        final box = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byType(GlassButton),
            matching: find.byWidgetPredicate(
              (w) => w is DecoratedBox && w.decoration is ShapeDecoration,
            ),
          ),
        );
        expect((box.decoration as ShapeDecoration).color, equals(explicit));
      },
    );

    testWidgets('GlassIconButton forwards style: GlassButtonStyle.clear',
        (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        _wrap(
          child: GlassIconButton(
            icon: const Icon(CupertinoIcons.heart_fill),
            style: GlassButtonStyle.clear,
            buttonSize: GlassButtonSize.large,
            onPressed: () => tapped = true,
          ),
        ),
      );
      final glass = tester.widget<AdaptiveGlass>(find.byType(AdaptiveGlass));
      expect(glass.settings, equals(LiquidGlassSettings.ios27Clear));
      expect(glass.useOwnLayer, isTrue);
      await tester.tap(find.byType(GlassIconButton));
      expect(tapped, isTrue);
    });

    testWidgets(
      'renders with ios27Clear across GlassQuality.standard and minimal in '
      'both light and dark themes',
      (tester) async {
        for (final quality in const [
          GlassQuality.standard,
          GlassQuality.minimal,
        ]) {
          for (final brightness in Brightness.values) {
            var taps = 0;
            await tester.pumpWidget(
              _wrap(
                brightness: brightness,
                child: GlassButton.custom(
                  style: GlassButtonStyle.clear,
                  size: GlassButtonSize.medium,
                  quality: quality,
                  onTap: () => taps++,
                  child: const Text('Clear'),
                ),
              ),
            );
            final glass = tester.widget<AdaptiveGlass>(
              find.byType(AdaptiveGlass),
            );
            expect(glass.quality, equals(quality));
            expect(glass.settings, equals(LiquidGlassSettings.ios27Clear));
            expect(glass.useOwnLayer, isTrue);
            await tester.tap(find.text('Clear'));
            expect(taps, equals(1), reason: '$quality $brightness');
          }
        }
      },
    );
  });

  group('GlassButtonSize presets', () {
    test('static constants match calibrated iOS 27.0 enum metrics', () {
      expect(GlassButtonSize.mini.minHeight, 28.0);
      expect(GlassButtonSize.small.minHeight, 28.0);
      expect(GlassButtonSize.medium.minHeight, 34.0);
      expect(GlassButtonSize.large.minHeight, 50.0);

      expect(
        GlassButtonSize.mini.padding,
        const EdgeInsetsDirectional.symmetric(horizontal: 10, vertical: 5),
      );
      expect(
        GlassButtonSize.small.padding,
        const EdgeInsetsDirectional.symmetric(horizontal: 10, vertical: 5),
      );
      expect(
        GlassButtonSize.medium.padding,
        const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 7),
      );
      expect(
        GlassButtonSize.large.padding,
        const EdgeInsetsDirectional.symmetric(horizontal: 20, vertical: 15),
      );

      expect(GlassButtonSize.mini.fontSize, 15.0);
      expect(GlassButtonSize.small.fontSize, 15.0);
      expect(GlassButtonSize.medium.fontSize, 17.0);
      expect(GlassButtonSize.large.fontSize, 17.0);

      expect(GlassButtonSize.mini.iconSize, 18.0);
      expect(GlassButtonSize.small.iconSize, 18.0);
      expect(GlassButtonSize.medium.iconSize, 21.0);
      expect(GlassButtonSize.large.iconSize, 22.0);
    });

    testWidgets(
      'GlassButton icon constructor stays const, applies size presets, keeps '
      '56pt legacy default, and lets explicit dimensions win',
      (tester) async {
        const legacy = GlassButton(
          icon: Icon(CupertinoIcons.add),
          onTap: _noop,
        );
        expect(legacy.width, 56.0);
        expect(legacy.height, 56.0);
        expect(legacy.iconSize, 24.0);

        for (final preset in GlassButtonSize.values) {
          final button = GlassButton(
            icon: const Icon(CupertinoIcons.add),
            size: preset,
            onTap: _noop,
          );
          expect(button.width, preset.minHeight);
          expect(button.height, preset.minHeight);
          expect(button.iconSize, preset.iconSize);
        }

        const miniConst = GlassButton(
          icon: Icon(CupertinoIcons.add),
          size: GlassButtonSize.mini,
          onTap: _noop,
        );
        const overridden = GlassButton(
          icon: Icon(CupertinoIcons.add),
          size: GlassButtonSize.large,
          width: 64,
          height: 52,
          iconSize: 26,
          onTap: _noop,
        );
        expect(miniConst.width, 28.0);
        expect(overridden.width, 64.0);
        expect(overridden.height, 52.0);
        expect(overridden.iconSize, 26.0);

        await tester.pumpWidget(_wrap(child: miniConst));
        expect(tester.getSize(find.byType(GlassButton)), const Size(28, 28));
      },
    );

    testWidgets(
      'GlassButton.custom defaults to capsule when size is set, preserves '
      'LiquidOval when size is null, merges text/icon styles, and meets native heights',
      (tester) async {
        const legacy = GlassButton.custom(
          onTap: _noop,
          child: Text('Legacy'),
        );
        expect(legacy.shape, isA<LiquidOval>());

        const sized = GlassButton.custom(
          size: GlassButtonSize.medium,
          onTap: _noop,
          child: Text('Sized'),
        );
        expect(sized.shape, isA<LiquidRoundedSuperellipse>());

        const customShape = GlassButton.custom(
          size: GlassButtonSize.medium,
          shape: LiquidOval(),
          onTap: _noop,
          child: Text('Oval'),
        );
        expect(customShape.shape, isA<LiquidOval>());

        for (final preset in GlassButtonSize.values) {
          late TextStyle inheritedText;
          late double? inheritedIconSize;
          await tester.pumpWidget(
            _wrap(
              child: GlassButton.custom(
                size: preset,
                onTap: _noop,
                child: Builder(
                  builder: (context) {
                    inheritedText = DefaultTextStyle.of(context).style;
                    inheritedIconSize = IconTheme.of(context).size;
                    return const Text('Button');
                  },
                ),
              ),
            ),
          );
          expect(inheritedText.fontSize, preset.fontSize);
          expect(inheritedText.fontWeight, FontWeight.w400);
          expect(inheritedText.letterSpacing, preset.letterSpacing);
          expect(inheritedIconSize, preset.iconSize);
          final rendered = tester.getSize(find.byType(GlassButton));
          expect(rendered.height, closeTo(preset.minHeight, 1.0));
        }
      },
    );

    testWidgets(
      'GlassButtonSize applies extra vertical padding on compact presets only '
      'for tall-script locales (case-insensitive) without inflating large',
      (tester) async {
        expect(GlassButtonSize.isTallScriptLocale(const Locale('th')), isTrue);
        expect(GlassButtonSize.isTallScriptLocale(const Locale('TH')), isTrue);
        expect(GlassButtonSize.isTallScriptLocale(const Locale('ar')), isTrue);
        expect(GlassButtonSize.isTallScriptLocale(const Locale('hi')), isTrue);
        expect(GlassButtonSize.isTallScriptLocale(const Locale('en')), isFalse);
        expect(GlassButtonSize.isTallScriptLocale(const Locale('ja')), isFalse);
        expect(GlassButtonSize.isTallScriptLocale(null), isFalse);

        late EdgeInsetsDirectional enMedPad;
        late EdgeInsetsDirectional thMedPad;
        late EdgeInsetsDirectional enLargePad;
        late EdgeInsetsDirectional thLargePad;

        await tester.pumpWidget(
          _wrap(
            locale: const Locale('en'),
            child: Builder(
              builder: (context) {
                enMedPad = GlassButtonSize.medium.resolvePadding(context);
                enLargePad = GlassButtonSize.large.resolvePadding(context);
                return const GlassButton.custom(
                  size: GlassButtonSize.medium,
                  onTap: _noop,
                  child: Text('ตั้งค่า'),
                );
              },
            ),
          ),
        );
        final enHeight = tester.getSize(find.byType(GlassButton)).height;

        await tester.pumpWidget(
          _wrap(
            locale: const Locale('th'),
            child: Builder(
              builder: (context) {
                thMedPad = GlassButtonSize.medium.resolvePadding(context);
                thLargePad = GlassButtonSize.large.resolvePadding(context);
                return const GlassButton.custom(
                  size: GlassButtonSize.medium,
                  onTap: _noop,
                  child: Text('ตั้งค่า'),
                );
              },
            ),
          ),
        );
        final thHeight = tester.getSize(find.byType(GlassButton)).height;

        expect(thMedPad.vertical, equals(enMedPad.vertical + 4.0));
        expect(thMedPad.horizontal, equals(enMedPad.horizontal));
        expect(thLargePad, equals(enLargePad));
        expect(thHeight, closeTo(enHeight + 4.0, 0.5));
      },
    );

    testWidgets(
      'GlassIconButton stays const, preserves 44pt/12r legacy default, maps '
      'buttonSize presets, and respects explicit overrides',
      (tester) async {
        const legacy = GlassIconButton(
          icon: Icon(CupertinoIcons.star),
          onPressed: _noop,
        );
        expect(legacy.size, 44.0);
        expect(legacy.borderRadius, 12.0);

        for (final preset in GlassButtonSize.values) {
          final btn = GlassIconButton(
            icon: const Icon(CupertinoIcons.star),
            buttonSize: preset,
            shape: GlassIconButtonShape.roundedSquare,
            onPressed: _noop,
          );
          expect(btn.size, preset.minHeight);
          expect(btn.borderRadius, preset.iconButtonBorderRadius);

          await tester.pumpWidget(_wrap(child: btn));
          expect(
            tester.getSize(find.byType(GlassIconButton)),
            Size.square(preset.minHeight),
          );
          final iconTheme = tester.widget<IconTheme>(
            find
                .ancestor(
                  of: find.byIcon(CupertinoIcons.star),
                  matching: find.byType(IconTheme),
                )
                .first,
          );
          expect(iconTheme.data.size, preset.iconSize);
        }

        const overridden = GlassIconButton(
          icon: Icon(CupertinoIcons.star),
          buttonSize: GlassButtonSize.small,
          size: 40,
          iconSize: 20,
          borderRadius: 11,
          onPressed: _noop,
        );
        expect(overridden.size, 40.0);
        expect(overridden.iconSize, 20.0);
        expect(overridden.borderRadius, 11.0);
      },
    );
  });
}

void _noop() {}

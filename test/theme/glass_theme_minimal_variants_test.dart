import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/widgets/overlays/glass_alert_platter.dart';
import 'package:liquid_glass_widgets/theme/glass_theme_helpers.dart';

void main() {
  group('GlassThemeVariant.minimalLight / minimalDark', () {
    test('are minimal-quality frosted variants like minimal', () {
      for (final v in [
        GlassThemeVariant.minimalLight,
        GlassThemeVariant.minimalDark,
      ]) {
        expect(v.quality, GlassQuality.minimal);
        expect(v.settings!.blur, GlassThemeVariant.minimal.settings!.blur);
        expect(
          v.settings!.thickness,
          GlassThemeVariant.minimal.settings!.thickness,
        );
      }
    });

    test('take the iOS 27 tint of their brightness, a neutral one', () {
      final light = GlassThemeVariant.minimalLight.settings!.glassColor!;
      final dark = GlassThemeVariant.minimalDark.settings!.glassColor!;
      expect(light, GlassThemeSettings.ios27Light.glassColor);
      expect(dark, GlassThemeSettings.ios27Dark.glassColor);
      for (final c in [light, dark]) {
        expect(c.r, c.g, reason: 'no colour cast');
        expect(c.g, c.b, reason: 'no colour cast');
      }
    });
  });

  group('GlassThemeData.minimal', () {
    test('defaults match ios27 style with minimalLight and minimalDark', () {
      const theme = GlassThemeData.minimal();

      expect(theme.light, GlassThemeVariant.minimalLight);
      expect(theme.dark, GlassThemeVariant.minimalDark);
      expect(theme.style, GlassStyle.ios27);
      expect(theme.interaction, const GlassInteractionSettings());
      expect(theme.brightness, isNull);
      expect(
        theme,
        const GlassThemeData(
          light: GlassThemeVariant.minimalLight,
          dark: GlassThemeVariant.minimalDark,
        ),
      );
      expect(
        theme.hashCode,
        const GlassThemeData(
          light: GlassThemeVariant.minimalLight,
          dark: GlassThemeVariant.minimalDark,
        ).hashCode,
      );
    });

    test('forwards custom style, interaction, and brightness', () {
      const interaction = GlassInteractionSettings(
        stretch: 0.3,
        interactionScale: 1.05,
      );
      const theme = GlassThemeData.minimal(
        style: GlassStyle.ios26,
        interaction: interaction,
        brightness: Brightness.dark,
      );

      expect(theme.light, GlassThemeVariant.minimalLight);
      expect(theme.dark, GlassThemeVariant.minimalDark);
      expect(theme.style, GlassStyle.ios26);
      expect(theme.interaction, interaction);
      expect(theme.brightness, Brightness.dark);
    });

    testWidgets(
      'resolves minimalLight / minimalDark and GlassQuality.minimal by brightness',
      (tester) async {
        late GlassThemeVariant resolvedVariant;
        late GlassQuality? resolvedQuality;
        late GlassThemeSettings? resolvedSettings;
        late GlassStyle resolvedStyle;

        Widget buildApp({
          required Brightness appBrightness,
          GlassThemeData data = const GlassThemeData.minimal(),
        }) {
          return CupertinoApp(
            theme: CupertinoThemeData(brightness: appBrightness),
            home: GlassTheme(
              data: data,
              child: Builder(
                builder: (context) {
                  final theme = GlassThemeData.of(context);
                  resolvedVariant = theme.variantFor(context);
                  resolvedQuality = theme.qualityFor(context);
                  resolvedSettings = theme.settingsFor(context);
                  resolvedStyle = GlassThemeHelpers.resolveStyle(context);
                  return GlassButton.custom(
                    onTap: () {},
                    child: const Text('Minimal'),
                  );
                },
              ),
            ),
          );
        }

        // Light mode
        await tester.pumpWidget(buildApp(appBrightness: Brightness.light));
        expect(resolvedVariant, GlassThemeVariant.minimalLight);
        expect(resolvedQuality, GlassQuality.minimal);
        expect(resolvedSettings, GlassThemeVariant.minimalLight.settings);
        expect(resolvedStyle, GlassStyle.ios27);

        // Dark mode
        await tester.pumpWidget(buildApp(appBrightness: Brightness.dark));
        expect(resolvedVariant, GlassThemeVariant.minimalDark);
        expect(resolvedQuality, GlassQuality.minimal);
        expect(resolvedSettings, GlassThemeVariant.minimalDark.settings);
        expect(resolvedStyle, GlassStyle.ios27);

        // Explicit brightness override + non-default style preserves minimal settings
        await tester.pumpWidget(
          buildApp(
            appBrightness: Brightness.light,
            data: const GlassThemeData.minimal(
              style: GlassStyle.classic,
              brightness: Brightness.dark,
            ),
          ),
        );
        expect(resolvedVariant, GlassThemeVariant.minimalDark);
        expect(resolvedQuality, GlassQuality.minimal);
        expect(resolvedSettings, GlassThemeVariant.minimalDark.settings);
        expect(resolvedStyle, GlassStyle.classic);
      },
    );
  });

  group('#557 GlassQuality.minimal readability floor and minimalOpacity', () {
    test(
        'applyMinimalOpacityFloor keeps dark surfaces dark and light surfaces light',
        () {
      // Dark mode: translucent white ios27Dark tint must become dark charcoal,
      // NOT opaque white (which would make white text illegible).
      final darkLifted = GlassThemeHelpers.applyMinimalOpacityFloor(
        LiquidGlassSettings.ios27Dark.glassColor,
        isDark: true,
        minAlpha: 0.72,
      );
      expect(darkLifted.a, closeTo(0.72, 0.01));
      expect(
        darkLifted.computeLuminance(),
        lessThan(0.15),
        reason: 'Dark-mode minimal floor must blend against dark charcoal so '
            'white foreground text stays high-contrast.',
      );

      // Light mode: translucent light tint stays bright frosted white.
      final lightLifted = GlassThemeHelpers.applyMinimalOpacityFloor(
        LiquidGlassSettings.ios27Light.glassColor,
        isDark: false,
        minAlpha: 0.82,
      );
      expect(lightLifted.a, closeTo(0.82, 0.01));
      expect(lightLifted.computeLuminance(), greaterThan(0.85));

      // Colors already at or above the floor pass through unchanged.
      const alreadyOpaque = Color(0xE0102030);
      expect(
        GlassThemeHelpers.applyMinimalOpacityFloor(
          alreadyOpaque,
          isDark: true,
          minAlpha: 0.72,
        ),
        equals(alreadyOpaque),
      );
    });

    testWidgets(
      'resolveGlassAlertPlatterSettings and overlay platters enforce legible '
      'contrast and blur at GlassQuality.minimal in light and dark mode',
      (tester) async {
        late LiquidGlassSettings darkAlert;
        late LiquidGlassSettings lightAlert;
        late LiquidGlassSettings darkMenu;
        late LiquidGlassSettings darkNonOverlay;

        await tester.pumpWidget(
          CupertinoApp(
            theme: const CupertinoThemeData(brightness: Brightness.dark),
            home: GlassTheme(
              data: const GlassThemeData.ios27(),
              child: GlassAdaptiveScope(
                minQuality: GlassQuality.minimal,
                maxQuality: GlassQuality.minimal,
                initialQuality: GlassQuality.minimal,
                child: Builder(
                  builder: (context) {
                    darkAlert = resolveGlassAlertPlatterSettings(
                      context,
                      effectiveQuality: GlassQuality.minimal,
                    );
                    darkMenu = GlassThemeHelpers.resolveSettings(
                      context,
                      isOverlayPlatter: true,
                      quality: GlassQuality.minimal,
                    );
                    darkNonOverlay = GlassThemeHelpers.resolveSettings(
                      context,
                      isOverlayPlatter: false,
                      quality: GlassQuality.minimal,
                    );
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          ),
        );

        expect(darkAlert.glassColor.a, greaterThanOrEqualTo(0.71));
        expect(darkAlert.glassColor.computeLuminance(), lessThan(0.15));
        expect(darkAlert.blur, greaterThanOrEqualTo(18.0));

        expect(darkMenu.glassColor.a, greaterThanOrEqualTo(0.71));
        expect(darkMenu.glassColor.computeLuminance(), lessThan(0.15));
        expect(darkMenu.blur, greaterThanOrEqualTo(14.0));

        // Non-overlay surfaces retain their translucent tint when no
        // minimalOpacity is configured on GlassAdaptiveScope.
        expect(
          darkNonOverlay.glassColor,
          equals(LiquidGlassSettings.ios27Dark.glassColor),
        );

        await tester.pumpWidget(
          CupertinoApp(
            theme: const CupertinoThemeData(brightness: Brightness.light),
            home: GlassTheme(
              data: const GlassThemeData.ios27(),
              child: GlassAdaptiveScope(
                minQuality: GlassQuality.minimal,
                maxQuality: GlassQuality.minimal,
                initialQuality: GlassQuality.minimal,
                child: Builder(
                  builder: (context) {
                    lightAlert = resolveGlassAlertPlatterSettings(
                      context,
                      effectiveQuality: GlassQuality.minimal,
                    );
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          ),
        );

        expect(lightAlert.glassColor.a, greaterThanOrEqualTo(0.81));
        expect(lightAlert.glassColor.computeLuminance(), greaterThan(0.85));
        expect(lightAlert.blur, greaterThanOrEqualTo(18.0));
      },
    );

    testWidgets(
      'GlassAdaptiveScopeConfig.minimalOpacity enforces a floor in '
      '_FrostedFallback even for explicit per-widget settings while '
      'respecting GlassBodyMode.clear',
      (tester) async {
        late double? scopeOpacity;

        await tester.pumpWidget(
          CupertinoApp(
            theme: const CupertinoThemeData(brightness: Brightness.dark),
            home: LiquidGlassWidgets.wrap(
              adaptiveQuality: true,
              adaptiveConfig: const GlassAdaptiveScopeConfig(
                minQuality: GlassQuality.minimal,
                maxQuality: GlassQuality.minimal,
                initialQuality: GlassQuality.minimal,
                minimalOpacity: 0.78,
              ),
              child: Builder(
                builder: (context) {
                  scopeOpacity =
                      GlassAdaptiveScopeData.maybeOf(context)?.minimalOpacity;
                  return const Column(
                    children: [
                      SizedBox(
                        key: Key('adaptive-explicit'),
                        width: 120,
                        height: 48,
                        child: AdaptiveGlass(
                          shape: LiquidRoundedSuperellipse(borderRadius: 16),
                          quality: GlassQuality.minimal,
                          settings: LiquidGlassSettings(
                            glassColor: Color(0x1FFFFFFF),
                            blur: 0.6,
                            frost: 8,
                          ),
                          child: Text('Explicit'),
                        ),
                      ),
                      SizedBox(
                        key: Key('clear-explicit'),
                        width: 120,
                        height: 48,
                        child: AdaptiveGlass(
                          shape: LiquidRoundedSuperellipse(borderRadius: 16),
                          quality: GlassQuality.minimal,
                          settings: LiquidGlassSettings(
                            glassColor: Color(0x1FFFFFFF),
                            bodyMode: GlassBodyMode.clear,
                            blur: 8,
                          ),
                          child: Text('Clear'),
                        ),
                      ),
                      SizedBox(
                        key: Key('dormant-zero'),
                        width: 120,
                        height: 48,
                        child: AdaptiveGlass(
                          shape: LiquidRoundedSuperellipse(borderRadius: 16),
                          quality: GlassQuality.minimal,
                          settings: LiquidGlassSettings(
                            glassColor: Color(0x00FFFFFF),
                            blur: 0,
                            frost: 0,
                          ),
                          child: Text('Dormant'),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
        await tester.pump();

        expect(scopeOpacity, equals(0.78));

        // Explicit non-clear surface gets lifted to minimalOpacity (0.78) on
        // a dark charcoal base AND gets a BackdropFilter from frost -> blur.
        final explicitBox = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byKey(const Key('adaptive-explicit')),
            matching: find.byType(DecoratedBox),
          ),
        );
        final explicitColor = (explicitBox.decoration as BoxDecoration).color!;
        expect(explicitColor.a, closeTo(0.78, 0.01));
        expect(explicitColor.computeLuminance(), lessThan(0.15));
        expect(
          find.descendant(
            of: find.byKey(const Key('adaptive-explicit')),
            matching: find.byType(BackdropFilter),
          ),
          findsOneWidget,
        );

        // GlassBodyMode.clear preserves its exact alpha untouched.
        final clearBox = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byKey(const Key('clear-explicit')),
            matching: find.byType(DecoratedBox),
          ),
        );
        final clearColor = (clearBox.decoration as BoxDecoration).color!;
        expect(clearColor.a, closeTo(0x1F / 255.0, 0.01));

        // Dormant / zero-blur + zero-alpha surfaces (such as clear indicator
        // lenses or dormant morphing sheets) are not inflated by
        // minimalOpacity.
        final dormantBox = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.byKey(const Key('dormant-zero')),
            matching: find.byType(DecoratedBox),
          ),
        );
        final dormantColor = (dormantBox.decoration as ShapeDecoration).color!;
        expect(dormantColor.a, lessThanOrEqualTo(0.06));
      },
    );
  });
}

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() {
  group('GlassThemeSettings', () {
    test('applyTo preserves base settings when override is empty', () {
      const base = LiquidGlassSettings(
        thickness: 10.0,
        blur: 15.0,
        glassColor: Color(0x33FFFFFF),
        lightIntensity: 0.5,
        ambientStrength: 0.2,
      );

      const themeOverride = GlassThemeSettings();
      final merged = themeOverride.applyTo(base);

      expect(merged.thickness, equals(base.thickness));
      expect(merged.blur, equals(base.blur));
      expect(merged.glassColor, equals(base.glassColor));
      expect(merged.lightIntensity, equals(base.lightIntensity));
      expect(merged.ambientStrength, equals(base.ambientStrength));
    });

    test('applyTo overwrites only non-null fields from override', () {
      const base = LiquidGlassSettings(
        thickness: 10.0,
        blur: 15.0,
        glassColor: Color(0x33FFFFFF),
        refractiveIndex: 1.1,
      );

      // Only override thickness and glassColor
      const themeOverride = GlassThemeSettings(
        thickness: 50.0,
        glassColor: Color(0x88FF0000),
      );

      final merged = themeOverride.applyTo(base);

      // Overwritten fields
      expect(merged.thickness, equals(50.0));
      expect(merged.glassColor, equals(const Color(0x88FF0000)));

      // Preserved fields
      expect(merged.blur, equals(15.0));
      expect(merged.refractiveIndex, equals(1.1));
    });

    test('applyTo correctly applies explicit zero values', () {
      const base = LiquidGlassSettings(
        thickness: 20.0,
        blur: 15.0,
        ambientStrength: 10.0,
      );

      const themeOverride = GlassThemeSettings(
        thickness: 0.0, // explicitly zero
        ambientStrength: 0.0, // explicitly zero
      );

      final merged = themeOverride.applyTo(base);

      expect(merged.thickness, equals(0.0));
      expect(merged.ambientStrength, equals(0.0));
      expect(merged.blur, equals(15.0)); // preserved
    });

    test('copyWith only updates specified fields', () {
      const initial = GlassThemeSettings(
        thickness: 30.0,
        blur: 10.0,
      );

      final updated = initial.copyWith(thickness: 50.0);

      expect(updated.thickness, equals(50.0));
      expect(updated.blur, equals(10.0));
    });

    test('equality checks all fields', () {
      const settingsA = GlassThemeSettings(thickness: 30.0, blur: 10.0);
      const settingsB = GlassThemeSettings(thickness: 30.0, blur: 10.0);
      const settingsC = GlassThemeSettings(thickness: 30.0, blur: 15.0);
      const settingsD = GlassThemeSettings(thickness: 30.0);

      expect(settingsA, equals(settingsB));
      expect(settingsA, isNot(equals(settingsC)));
      expect(settingsA, isNot(equals(settingsD)));

      expect(settingsA.hashCode, equals(settingsB.hashCode));
      expect(settingsA.hashCode, isNot(equals(settingsC.hashCode)));
    });
  });

  group('shadow override', () {
    List<BoxShadow> makeShadow() => [
          const BoxShadow(color: Color(0x33000000), blurRadius: 8),
        ];

    test('== and hashCode compare shadow lists by value', () {
      final a = GlassThemeSettings(shadow: makeShadow(), shadowElevation: 1);
      final b = GlassThemeSettings(shadow: makeShadow(), shadowElevation: 1);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(const GlassThemeSettings(shadowElevation: 1)));
    });

    test('lerp interpolates shadows and falls back to a step when one is null',
        () {
      const a = GlassThemeSettings(
        shadow: [BoxShadow(color: Color(0xFF000000), blurRadius: 0)],
      );
      const b = GlassThemeSettings(
        shadow: [BoxShadow(color: Color(0xFF000000), blurRadius: 10)],
      );
      final mid = GlassThemeSettings.lerp(a, b, 0.5)!;
      expect(mid.shadow!.single.blurRadius, 5);

      final stepped =
          GlassThemeSettings.lerp(a, const GlassThemeSettings(), 0.7)!;
      expect(stepped.shadow, isNull);
    });

    test(
        'applyTo preserves bodyMode, platformViewMode, and internal base fields',
        () {
      const base = LiquidGlassSettings(
        thickness: 24.0,
        blur: 6.0,
        bodyMode: GlassBodyMode.clear,
        platformViewMode: PlatformViewGlassMode.passthrough,
        backerColor: Color(0x59000000),
        platformViewFallbackColor: Color(0xFF111111),
      );

      const override = GlassThemeSettings(thickness: 36.0);
      final merged = override.applyTo(base);

      expect(merged.thickness, equals(36.0));
      expect(merged.blur, equals(6.0));
      expect(merged.bodyMode, equals(GlassBodyMode.clear));
      expect(
        merged.platformViewMode,
        equals(PlatformViewGlassMode.passthrough),
      );
      expect(merged.backerColor, equals(const Color(0x59000000)));
      expect(
        merged.platformViewFallbackColor,
        equals(const Color(0xFF111111)),
      );
    });
  });
}

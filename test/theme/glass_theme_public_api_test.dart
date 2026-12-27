import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() {
  group('Public theme-capture and resolveSettings exports', () {
    testWidgets(
      'GlassInternalCupertinoTheme, GlassInternalGlassTheme, and '
      'GlassTheme.resolveSettings are usable from the package root barrel',
      (tester) async {
        late LiquidGlassSettings darkOverlaySettings;
        late Brightness innerCupertinoBrightness;
        late GlassStyle innerGlassStyle;

        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

        await tester.pumpWidget(
          CupertinoApp(
            home: GlassTheme(
              data: const GlassThemeData.ios27(),
              child: GlassInternalGlassTheme(
                data: const GlassThemeData.ios26(),
                child: GlassInternalCupertinoTheme(
                  data: const CupertinoThemeData(brightness: Brightness.dark),
                  child: Builder(
                    builder: (context) {
                      innerCupertinoBrightness =
                          CupertinoTheme.brightnessOf(context);
                      innerGlassStyle = GlassThemeData.of(context).style;
                      darkOverlaySettings = GlassTheme.resolveSettings(
                        context,
                        isOverlayPlatter: true,
                        quality: GlassQuality.minimal,
                      );
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ),
            ),
          ),
        );

        expect(innerCupertinoBrightness, Brightness.dark);
        expect(innerGlassStyle, GlassStyle.ios26);
        expect(darkOverlaySettings.glassColor.a, greaterThanOrEqualTo(0.72));
        expect(
            darkOverlaySettings.glassColor.computeLuminance(), lessThan(0.15));
        expect(darkOverlaySettings.blur, greaterThanOrEqualTo(14.0));
      },
    );
  });
}

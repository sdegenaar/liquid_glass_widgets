// A sheet opened and closed with the slide transition must dispose the curve
// that transition runs on.
//
// `GlassModalSheet.show` built its slide transition with a new
// `CurvedAnimation` on every build of the transition and never disposed any
// of them. The route now makes one on the first build and disposes it with
// the route.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/widgets/shared/glass_effect.dart';

void main() {
  // The package's flutter_test_config.dart does not enable leak tracking, so
  // `experimentalLeakTesting` alone tracks nothing. Enabling it here, before
  // any test is declared, adds the leak check to this file only.
  LeakTesting.enable();

  // Process-wide 1x1 stand-in images, built once for the app's life. Built
  // here, before any test is tracked, so they are not counted as leaks.
  setUpAll(() {
    expect(LightweightLiquidGlass.dummyImage, isNotNull);
    expect(GlassEffect.dummyImage, isNotNull);
  });

  testWidgets(
    'a sheet opened and closed disposes its slide curve',
    experimentalLeakTesting:
        LeakTesting.settings.withTracked(allNotDisposed: true),
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => GlassModalSheet.show<void>(
                  context: context,
                  builder: (context) => const Text('Sheet Content'),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('Sheet Content'), findsOneWidget);

      // A barrier tap closes it with the same slide, in reverse.
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(find.text('Sheet Content'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );
}

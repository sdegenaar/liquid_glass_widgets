import 'dart:async';

import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/src/widgets/surfaces/vertical_bar_regions.dart';
import 'package:liquid_glass_widgets/widgets/shared/glass_effect.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // Pre-warm intentional process-wide singletons before leak tracking starts
  // so tests that lazily touch them do not attribute static singletons as
  // per-test leaks.
  LightweightLiquidGlass.dummyImage;
  GlassEffect.dummyImage;
  VerticalBarRegions.instance;

  LeakTesting.enable();
  LeakTesting.settings =
      LeakTesting.settings.withTrackedAll().withTracked(allNotDisposed: true);
  await testMain();
}
